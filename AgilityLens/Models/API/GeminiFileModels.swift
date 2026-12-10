import Foundation

struct GeminiFileEnvelope: Decodable, Sendable {
    let file: GeminiUploadedFile
}

struct GeminiUploadedFile: Decodable, Sendable {
    let name: String
    let displayName: String?
    let mimeType: String?
    let sizeBytes: String?
    let uri: String
    let state: String?
    let error: GeminiStatusError?
}

struct GeminiStatusError: Decodable, Sendable {
    let code: Int?
    let message: String?
}

struct GeminiAPIErrorEnvelope: Decodable, Sendable {
    let error: GeminiAPIErrorDetail?
}

struct GeminiAPIErrorDetail: Decodable, Sendable {
    let code: Int?
    let message: String?
    let status: String?
}

struct GeminiGenerateContentResponse: Decodable, Sendable {
    let candidates: [Candidate]?

    struct Candidate: Decodable, Sendable {
        let content: Content?
        let finishReason: String?
    }

    struct Content: Decodable, Sendable {
        let parts: [Part]?
    }

    struct Part: Decodable, Sendable {
        let text: String?
    }

    var firstText: String? {
        candidates?.first?.content?.parts?.compactMap(\.text).joined()
    }
}
