import Foundation
import WebKit
import OSLog

/// WKWebView の JavaScript ブリッジから通信を受信し、KanColleTrafficSource として配信するクラス
public final class TrafficBridge: NSObject, KanColleTrafficSource, WKScriptMessageHandler, @unchecked Sendable {
    public static let handlerName = "kcsapiBridge"

    public let packetStream: AsyncStream<RawAPIPacket>
    private let continuation: AsyncStream<RawAPIPacket>.Continuation
    private let logger = Logger(subsystem: "com.kcanotify.ios", category: "TrafficBridge")

    private let lock = NSLock()
    private var _capturedCount: Int = 0
    public var capturedCount: Int {
        lock.withLock { _capturedCount }
    }

    public override init() {
        var streamContinuation: AsyncStream<RawAPIPacket>.Continuation!
        self.packetStream = AsyncStream<RawAPIPacket>(bufferingPolicy: .bufferingNewest(256)) { continuation in
            streamContinuation = continuation
        }
        self.continuation = streamContinuation
        super.init()
    }

    deinit {
        continuation.finish()
    }

    @MainActor
    public func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard message.name == Self.handlerName else { return }
        guard let dict = message.body as? [String: Any] else {
            logger.warning("Invalid message body type received from kcsapiBridge")
            return
        }

        guard
            let urlString = dict["url"] as? String,
            let url = URL(string: urlString),
            let responseText = dict["responseText"] as? String
        else {
            logger.warning("Missing required fields (url or responseText) in kcsapiBridge payload")
            return
        }

        let method = (dict["method"] as? String) ?? "POST"
        let requestBody = (dict["requestBody"] as? String) ?? ""
        let timestamp: Date
        if let tsMillis = dict["timestamp"] as? Double {
            timestamp = Date(timeIntervalSince1970: tsMillis / 1000.0)
        } else {
            timestamp = Date()
        }

        let packet = RawAPIPacket(
            url: url,
            method: method,
            requestBody: requestBody,
            responseText: responseText,
            timestamp: timestamp
        )

        lock.withLock {
            _capturedCount += 1
        }

        logger.debug("Captured API: \(packet.endpoint, privacy: .public) (\(responseText.count) chars)")
        continuation.yield(packet)
    }
}
