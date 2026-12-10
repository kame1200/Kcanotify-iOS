import Foundation

public enum SVDataDecodeError: Error, LocalizedError, Sendable {
    case invalidEncoding
    case apiErrorResult(code: Int, message: String)
    case missingDataPayload
    case jsonDecodingFailed(underlying: String)

    public var errorDescription: String? {
        switch self {
        case .invalidEncoding:
            return "レスポンス文字列のUTF-8変換に失敗しました。"
        case .apiErrorResult(let code, let message):
            return "艦これAPIエラー (code: \(code)): \(message)"
        case .missingDataPayload:
            return "api_data フィールドが存在しません。"
        case .jsonDecodingFailed(let underlying):
            return "JSONデコードエラー: \(underlying)"
        }
    }
}

public struct SVDataEnvelope<T: Decodable & Sendable>: Decodable, Sendable {
    public let api_result: Int
    public let api_result_msg: String?
    public let api_data: T?
}

public struct EmptyAPIData: Decodable, Sendable {}

public struct SVDataDecoder: Sendable {
    private let decoder: JSONDecoder

    public init() {
        self.decoder = JSONDecoder()
    }

    public static func stripPrefix(_ rawText: String) -> Data? {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        let jsonString: String
        if trimmed.hasPrefix("svdata=") {
            jsonString = String(trimmed.dropFirst("svdata=".count))
        } else {
            jsonString = trimmed
        }
        return jsonString.data(using: .utf8)
    }

    public func decode<T: Decodable & Sendable>(_ type: T.Type, from rawText: String) throws -> T {
        guard let data = Self.stripPrefix(rawText) else {
            throw SVDataDecodeError.invalidEncoding
        }
        do {
            let envelope = try decoder.decode(SVDataEnvelope<T>.self, from: data)
            guard envelope.api_result == 1 else {
                throw SVDataDecodeError.apiErrorResult(
                    code: envelope.api_result,
                    message: envelope.api_result_msg ?? "Unknown error"
                )
            }
            guard let payload = envelope.api_data else {
                throw SVDataDecodeError.missingDataPayload
            }
            return payload
        } catch let err as SVDataDecodeError {
            throw err
        } catch {
            throw SVDataDecodeError.jsonDecodingFailed(underlying: String(describing: error))
        }
    }

    public func verifySuccess(from rawText: String) throws {
        guard let data = Self.stripPrefix(rawText) else {
            throw SVDataDecodeError.invalidEncoding
        }
        let envelope = try decoder.decode(SVDataEnvelope<EmptyAPIData>.self, from: data)
        guard envelope.api_result == 1 else {
            throw SVDataDecodeError.apiErrorResult(
                code: envelope.api_result,
                message: envelope.api_result_msg ?? "Unknown error"
            )
        }
    }

    public static func parseFormBody(_ body: String) -> [String: String] {
        var result: [String: String] = [:]
        for pair in body.split(separator: "&") {
            let kv = pair.split(separator: "=", maxSplits: 1)
            if kv.count == 2 {
                let key = String(kv[0]).removingPercentEncoding ?? String(kv[0])
                let val = String(kv[1]).removingPercentEncoding ?? String(kv[1])
                result[key] = val
            }
        }
        return result
    }
}
