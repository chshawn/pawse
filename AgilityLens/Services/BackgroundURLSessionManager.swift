import Foundation

/// Manages a native iOS background URLSession (`URLSessionConfiguration.background`) so large video uploads
/// and long-running Gemini `generateContent` requests continue running via `nsurlsessiond` even when the user
/// switches to other apps or locks their iPhone.
final class BackgroundURLSessionManager: NSObject, @unchecked Sendable {
    static let shared = BackgroundURLSessionManager()
    static let sessionIdentifier = "com.chshawn.pawse.background-transfer"

    private final class TaskBox {
        var responseData = Data()
        var onProgress: (@Sendable (Double) -> Void)?
        var continuation: CheckedContinuation<(Data, URLResponse), Error>?
        var temporaryBodyFileToDelete: URL?
    }

    private let lock = NSLock()
    private var tasks: [Int: TaskBox] = [:]
    private var systemBackgroundCompletionHandler: (() -> Void)?
    private lazy var backgroundSession: URLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: Self.sessionIdentifier)
        config.isDiscretionary = false
        config.sessionSendsLaunchEvents = true
        config.waitsForConnectivity = true
        config.timeoutIntervalForRequest = 360
        config.timeoutIntervalForResource = 1800
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    private override init() {
        super.init()
        // Touch the lazy session early so iOS can reattach any in-flight background transfers on launch.
        _ = backgroundSession
    }

    func registerSystemCompletionHandler(_ handler: @escaping () -> Void) {
        lock.lock()
        systemBackgroundCompletionHandler = handler
        lock.unlock()
    }

    /// Streams a file on disk using a background `URLSessionUploadTask`, returning the server response body.
    /// Continues running even when the app is backgrounded or the iPhone is locked.
    func uploadFile(
        request: URLRequest,
        fileURL: URL,
        deleteFileOnCompletion: Bool = false,
        onProgress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> (Data, URLResponse) {
        try await withCheckedThrowingContinuation { continuation in
            let task = backgroundSession.uploadTask(with: request, fromFile: fileURL)
            let box = TaskBox()
            box.onProgress = onProgress
            box.continuation = continuation
            if deleteFileOnCompletion {
                box.temporaryBodyFileToDelete = fileURL
            }

            lock.lock()
            tasks[task.taskIdentifier] = box
            lock.unlock()

            task.resume()
        }
    }

    /// Writes a JSON payload to a temporary file and sends it via background `URLSessionUploadTask`
    /// so long-running Gemini `generateContent` requests also survive app switching and screen lock.
    func postJSONInBackground(
        request: URLRequest,
        jsonData: Data
    ) async throws -> (Data, URLResponse) {
        let tempFile = FileManager.default.temporaryDirectory
            .appendingPathComponent("pawse_req_\(UUID().uuidString).json")
        try jsonData.write(to: tempFile, options: .atomic)

        var cleanRequest = request
        cleanRequest.httpBody = nil
        return try await uploadFile(
            request: cleanRequest,
            fileURL: tempFile,
            deleteFileOnCompletion: true,
            onProgress: nil
        )
    }
}

extension BackgroundURLSessionManager: URLSessionDataDelegate, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        guard totalBytesExpectedToSend > 0 else { return }
        let fraction = min(1.0, max(0.0, Double(totalBytesSent) / Double(totalBytesExpectedToSend)))

        lock.lock()
        let callback = tasks[task.taskIdentifier]?.onProgress
        lock.unlock()

        callback?(fraction)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.lock()
        tasks[dataTask.taskIdentifier]?.responseData.append(data)
        lock.unlock()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        lock.lock()
        let box = tasks.removeValue(forKey: task.taskIdentifier)
        lock.unlock()

        if let tempURL = box?.temporaryBodyFileToDelete {
            try? FileManager.default.removeItem(at: tempURL)
        }

        guard let continuation = box?.continuation else { return }

        if let error {
            continuation.resume(throwing: error)
        } else if let response = task.response {
            continuation.resume(returning: (box?.responseData ?? Data(), response))
        } else {
            continuation.resume(throwing: URLError(.badServerResponse))
        }
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        lock.lock()
        let handler = systemBackgroundCompletionHandler
        systemBackgroundCompletionHandler = nil
        lock.unlock()

        if let handler {
            DispatchQueue.main.async {
                handler()
            }
        }
    }
}
