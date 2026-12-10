import Foundation

/// 艦これAPI通信ストリームを提供する抽象プロトコル
public protocol KanColleTrafficSource: Sendable {
    var packetStream: AsyncStream<RawAPIPacket> { get }
}
