import Foundation

enum GeminiClientError: LocalizedError {
    case missingAPIKey
    case invalidURL
    case httpError(statusCode: Int, message: String)
    case uploadSessionMissingURL
    case fileProcessingFailed(String)
    case fileProcessingTimeout
    case emptyModelResponse
    case schemaParseFailure(String)
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Gemini API key is missing. Add your key in Settings before running live analysis."
        case .invalidURL:
            return "Failed to construct Gemini API endpoint URL."
        case .httpError(let code, let message):
            return "Gemini API error (HTTP \(code)): \(message)"
        case .uploadSessionMissingURL:
            return "Gemini File API did not return a resumable upload URL."
        case .fileProcessingFailed(let message):
            return "Gemini failed to process the uploaded video: \(message)"
        case .fileProcessingTimeout:
            return "Timed out waiting for Gemini to process the uploaded video. Please try again."
        case .emptyModelResponse:
            return "Gemini returned an empty response. Try again or switch models in Settings."
        case .schemaParseFailure(let detail):
            return "Could not parse structured JSON from Gemini: \(detail)"
        case .networkError(let detail):
            return "Network error: \(detail)"
        }
    }
}

enum AnalysisPipelineStage: Int, CaseIterable, Sendable {
    case compressing = 0
    case uploading = 1
    case indexing = 2
    case analyzing = 3
    case saving = 4

    var title: String {
        switch self {
        case .compressing: return "Compress Video (1080p + Audio)"
        case .uploading: return "Upload to Gemini"
        case .indexing: return "Process & Index Video"
        case .analyzing: return "AI Judging & Coaching"
        case .saving: return "Save Run Report"
        }
    }
}

final class GeminiClient: Sendable {
    private static let baseHost = "https://generativelanguage.googleapis.com"
    private static let requestTimeoutSeconds: TimeInterval = 360
    private static let resourceTimeoutSeconds: TimeInterval = 900
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = Self.requestTimeoutSeconds
        config.timeoutIntervalForResource = Self.resourceTimeoutSeconds
        config.waitsForConnectivity = true
        self.session = URLSession(configuration: config)
    }

    // MARK: - Pass 1: Course Map Extraction

    func extractCourseMap(
        jpegData: Data,
        model: GeminiModelOption,
        apiKey: String
    ) async throws -> [CourseManifestItem] {
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GeminiClientError.missingAPIKey
        }

        guard let url = URL(string: "\(Self.baseHost)/v1beta/models/\(model.rawValue):generateContent") else {
            throw GeminiClientError.invalidURL
        }

        let payload: [String: Any] = [
            "contents": [
                [
                    "role": "user",
                    "parts": [
                        [
                            "inlineData": [
                                "mimeType": "image/jpeg",
                                "data": jpegData.base64EncodedString()
                            ]
                        ],
                        [
                            "text": PromptBuilder.courseMapExtractionPrompt()
                        ]
                    ]
                ]
            ],
            "generationConfig": [
                "temperature": 0.1,
                "responseMimeType": "application/json",
                "responseSchema": GeminiResponseSchemas.courseMapSchema
            ]
        ]

        let responseData = try await postJSON(url: url, apiKey: apiKey, body: payload)
        let text = try extractTextFromGenerateContent(data: responseData)
        let decoded: CourseMapExtractionDTO = try decodeStructuredJSON(text)
        return decoded.obstacles.sorted { $0.number < $1.number }
    }

    // MARK: - Pass 2: Upload Video + Poll + Analyze

    func uploadAndAnalyzeVideo(
        videoURL: URL,
        mapJPEGData: Data?,
        verifiedManifest: [CourseManifestItem]?,
        cameraViewpoint: CameraViewpoint = .auto,
        obstacleRange: ClosedRange<Int>? = nil,
        runContextNotes: String = "",
        profile: HandlerProfile,
        apiKey: String,
        onUploadProgress: @escaping @Sendable (Double) -> Void,
        onStageChange: @escaping @Sendable (AnalysisPipelineStage, String) -> Void
    ) async throws -> RunAnalysisResponseDTO {
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GeminiClientError.missingAPIKey
        }

        // 1. Start resumable upload session
        onStageChange(.uploading, "Starting resumable upload...")
        let fileAttributes = try FileManager.default.attributesOfItem(atPath: videoURL.path)
        let fileSize = (fileAttributes[.size] as? NSNumber)?.int64Value ?? 0
        let sizeMB = Double(fileSize) / (1024.0 * 1024.0)

        let uploadURL = try await startResumableUpload(
            displayName: videoURL.lastPathComponent,
            byteCount: fileSize,
            mimeType: "video/mp4",
            apiKey: apiKey
        )

        // 2. Stream MP4 bytes via background URLSession (survives screen lock & app switching)
        onStageChange(.uploading, String(format: "Uploading %.1f MB to Gemini...", sizeMB))
        let uploadedFile = try await uploadVideoBytes(
            uploadURL: uploadURL,
            fileURL: videoURL,
            byteCount: fileSize,
            onProgress: onUploadProgress
        )

        // Best-effort remote cleanup after analysis
        defer {
            let fileName = uploadedFile.name
            Task.detached(priority: .utility) { [weak self] in
                await self?.deleteRemoteFile(fileName: fileName, apiKey: apiKey)
            }
        }

        // 3. Poll until state == ACTIVE
        onStageChange(.indexing, "Indexing video frames & audio on Gemini...")
        let activeFile = try await pollFileUntilActive(fileName: uploadedFile.name, apiKey: apiKey)

        // 4. Run generateContent via background URLSession (survives screen lock & app switching)
        onStageChange(.analyzing, "Judging obstacles, audio cues & handling...")
        return try await runVideoGenerateContent(
            fileURI: activeFile.uri,
            mapJPEGData: mapJPEGData,
            verifiedManifest: verifiedManifest,
            cameraViewpoint: cameraViewpoint,
            obstacleRange: obstacleRange,
            runContextNotes: runContextNotes,
            profile: profile,
            apiKey: apiKey
        )
    }

    // MARK: - File API Helpers

    private func startResumableUpload(
        displayName: String,
        byteCount: Int64,
        mimeType: String,
        apiKey: String
    ) async throws -> URL {
        guard let url = URL(string: "\(Self.baseHost)/upload/v1beta/files") else {
            throw GeminiClientError.invalidURL
        }

        var request = URLRequest(url: url, timeoutInterval: Self.requestTimeoutSeconds)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.setValue("resumable", forHTTPHeaderField: "X-Goog-Upload-Protocol")
        request.setValue("start", forHTTPHeaderField: "X-Goog-Upload-Command")
        request.setValue("\(byteCount)", forHTTPHeaderField: "X-Goog-Upload-Header-Content-Length")
        request.setValue(mimeType, forHTTPHeaderField: "X-Goog-Upload-Header-Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let metadata: [String: Any] = [
            "file": ["display_name": displayName]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: metadata)

        let (data, response) = try await performDataRequest(request)
        try validateHTTPResponse(response, data: data)

        guard let http = response as? HTTPURLResponse,
              let uploadURLString = http.value(forHTTPHeaderField: "x-goog-upload-url"),
              let uploadURL = URL(string: uploadURLString) else {
            throw GeminiClientError.uploadSessionMissingURL
        }

        return uploadURL
    }

    private func uploadVideoBytes(
        uploadURL: URL,
        fileURL: URL,
        byteCount: Int64,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> GeminiUploadedFile {
        var request = URLRequest(url: uploadURL, timeoutInterval: Self.requestTimeoutSeconds)
        request.httpMethod = "POST"
        request.setValue("\(byteCount)", forHTTPHeaderField: "Content-Length")
        request.setValue("0", forHTTPHeaderField: "X-Goog-Upload-Offset")
        request.setValue("upload, finalize", forHTTPHeaderField: "X-Goog-Upload-Command")

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await BackgroundURLSessionManager.shared.uploadFile(
                request: request,
                fileURL: fileURL,
                deleteFileOnCompletion: false,
                onProgress: onProgress
            )
        } catch {
            throw GeminiClientError.networkError(error.localizedDescription)
        }

        try validateHTTPResponse(response, data: data)
        onProgress(1.0)

        do {
            let envelope = try JSONDecoder().decode(GeminiFileEnvelope.self, from: data)
            return envelope.file
        } catch {
            throw GeminiClientError.schemaParseFailure("File upload response: \(error.localizedDescription)")
        }
    }

    private func pollFileUntilActive(
        fileName: String,
        apiKey: String
    ) async throws -> GeminiUploadedFile {
        guard let url = URL(string: "\(Self.baseHost)/v1beta/\(fileName)") else {
            throw GeminiClientError.invalidURL
        }

        let maxAttempts = 45
        for attempt in 0..<maxAttempts {
            var request = URLRequest(url: url, timeoutInterval: Self.requestTimeoutSeconds)
            request.httpMethod = "GET"
            request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")

            let (data, response) = try await performDataRequest(request)
            try validateHTTPResponse(response, data: data)

            let file: GeminiUploadedFile
            do {
                file = try JSONDecoder().decode(GeminiUploadedFile.self, from: data)
            } catch {
                // Some endpoints wrap in {"file": ...}
                let envelope = try JSONDecoder().decode(GeminiFileEnvelope.self, from: data)
                file = envelope.file
            }

            switch file.state {
            case "ACTIVE":
                return file
            case "FAILED":
                throw GeminiClientError.fileProcessingFailed(file.error?.message ?? "Unknown processing error")
            default:
                let delaySeconds: UInt64 = attempt < 3 ? 2 : (attempt < 8 ? 3 : 5)
                try await Task.sleep(nanoseconds: delaySeconds * 1_000_000_000)
            }
        }

        throw GeminiClientError.fileProcessingTimeout
    }

    private func deleteRemoteFile(fileName: String, apiKey: String) async {
        guard let url = URL(string: "\(Self.baseHost)/v1beta/\(fileName)") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        _ = try? await session.data(for: request)
    }

    // MARK: - Video generateContent

    private func runVideoGenerateContent(
        fileURI: String,
        mapJPEGData: Data?,
        verifiedManifest: [CourseManifestItem]?,
        cameraViewpoint: CameraViewpoint,
        obstacleRange: ClosedRange<Int>?,
        runContextNotes: String,
        profile: HandlerProfile,
        apiKey: String
    ) async throws -> RunAnalysisResponseDTO {
        guard let url = URL(string: "\(Self.baseHost)/v1beta/models/\(profile.selectedModel.rawValue):generateContent") else {
            throw GeminiClientError.invalidURL
        }

        var parts: [[String: Any]] = [
            [
                "fileData": [
                    "mimeType": "video/mp4",
                    "fileUri": fileURI
                ],
                "videoMetadata": [
                    "fps": Int(profile.videoFPS.rounded())
                ]
            ]
        ]

        if let mapJPEGData {
            parts.append([
                "inlineData": [
                    "mimeType": "image/jpeg",
                    "data": mapJPEGData.base64EncodedString()
                ]
            ])
        }

        parts.append([
            "text": PromptBuilder.videoAnalysisUserPrompt(
                profile: profile,
                manifest: verifiedManifest,
                cameraViewpoint: cameraViewpoint,
                obstacleRange: obstacleRange,
                runContextNotes: runContextNotes
            )
        ])

        let payload: [String: Any] = [
            "systemInstruction": [
                "parts": [
                    ["text": PromptBuilder.videoAnalysisSystemInstruction()]
                ]
            ],
            "contents": [
                [
                    "role": "user",
                    "parts": parts
                ]
            ],
            "generationConfig": [
                "temperature": 0.2,
                "responseMimeType": "application/json",
                "responseSchema": GeminiResponseSchemas.runAnalysisSchema
            ]
        ]

        let responseData = try await postJSONInBackground(url: url, apiKey: apiKey, body: payload)
        let text = try extractTextFromGenerateContent(data: responseData)
        return try decodeStructuredJSON(text)
    }

    // MARK: - Shared HTTP & JSON Helpers

    private func postJSON(url: URL, apiKey: String, body: [String: Any]) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: Self.requestTimeoutSeconds)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await performDataRequest(request)
        try validateHTTPResponse(response, data: data)
        return data
    }

    private func postJSONInBackground(url: URL, apiKey: String, body: [String: Any]) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: Self.requestTimeoutSeconds)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let jsonData = try JSONSerialization.data(withJSONObject: body)

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await BackgroundURLSessionManager.shared.postJSONInBackground(
                request: request,
                jsonData: jsonData
            )
        } catch {
            throw GeminiClientError.networkError(error.localizedDescription)
        }

        try validateHTTPResponse(response, data: data)
        return data
    }

    private func performDataRequest(_ request: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await session.data(for: request)
        } catch {
            throw GeminiClientError.networkError(error.localizedDescription)
        }
    }

    private func validateHTTPResponse(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw GeminiClientError.networkError("Invalid server response.")
        }
        guard (200...299).contains(http.statusCode) else {
            let apiMessage = (try? JSONDecoder().decode(GeminiAPIErrorEnvelope.self, from: data))?.error?.message
            let fallback = String(data: data, encoding: .utf8) ?? "Unexpected server error"
            throw GeminiClientError.httpError(
                statusCode: http.statusCode,
                message: apiMessage ?? String(fallback.prefix(240))
            )
        }
    }

    private func extractTextFromGenerateContent(data: Data) throws -> String {
        let decoded = try JSONDecoder().decode(GeminiGenerateContentResponse.self, from: data)
        guard let text = decoded.firstText?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else {
            throw GeminiClientError.emptyModelResponse
        }
        return text
    }

    private func decodeStructuredJSON<T: Decodable>(_ rawText: String) throws -> T {
        // Strip accidental markdown fences if a model ever wraps JSON
        var cleaned = rawText
        if cleaned.hasPrefix("```") {
            cleaned = cleaned
                .replacingOccurrences(of: "```json", with: "")
                .replacingOccurrences(of: "```", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard let jsonData = cleaned.data(using: .utf8) else {
            throw GeminiClientError.schemaParseFailure("Response was not valid UTF-8.")
        }

        do {
            return try JSONDecoder().decode(T.self, from: jsonData)
        } catch {
            throw GeminiClientError.schemaParseFailure(error.localizedDescription)
        }
    }
}

private final class UploadProgressDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    private let onProgress: @Sendable (Double) -> Void

    init(onProgress: @escaping @Sendable (Double) -> Void) {
        self.onProgress = onProgress
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didSendBodyData bytesSent: Int64,
        totalBytesSent: Int64,
        totalBytesExpectedToSend: Int64
    ) {
        guard totalBytesExpectedToSend > 0 else { return }
        let fraction = min(1.0, max(0.0, Double(totalBytesSent) / Double(totalBytesExpectedToSend)))
        onProgress(fraction)
    }
}
