import Foundation

/// KCSAPIHook.js から抽出された /kcsapi/ 通信の生パケット
public struct RawAPIPacket: Sendable, Identifiable {
    public let id: UUID
    public let url: URL
    public let endpoint: String
    public let method: String
    public let requestBody: String
    public let responseText: String
    public let timestamp: Date

    public init(
        id: UUID = UUID(),
        url: URL,
        method: String,
        requestBody: String,
        responseText: String,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.url = url
        self.endpoint = Self.extractEndpoint(from: url)
        self.method = method
        self.requestBody = requestBody
        self.responseText = responseText
        self.timestamp = timestamp
    }

    private static func extractEndpoint(from url: URL) -> String {
        let path = url.path
        if let range = path.range(of: "/kcsapi/") {
            return String(path[range.lowerBound...])
        }
        return path
    }
}
