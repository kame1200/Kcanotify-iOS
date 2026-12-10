import Foundation
import Observation

@MainActor
@Observable
public final class QuestTracker {
    public private(set) var activeQuests: [Int: QuestItemDTO] = [:]
    public private(set) var localCounters: [Int: Int] = [:]

    private let decoder = SVDataDecoder()

    public init() {}

    public func process(endpoint: KCSAPIEndpoint, packet: RawAPIPacket) {
        switch endpoint {
        case .questList:
            if let dto = try? decoder.decode(QuestListResponseDTO.self, from: packet.responseText),
               let items = dto.api_list {
                for entry in items {
                    if case .quest(let q) = entry {
                        if q.api_state == 2 || q.api_state == 3 {
                            activeQuests[q.api_no] = q
                        } else {
                            activeQuests.removeValue(forKey: q.api_no)
                        }
                    }
                }
            }

        case .questClearItemGet:
            let params = SVDataDecoder.parseFormBody(packet.requestBody)
            if let qId = Int(params["api_quest_id"] ?? "") {
                activeQuests.removeValue(forKey: qId)
                localCounters.removeValue(forKey: qId)
            }

        case .sortieBattleResult:
            for (id, quest) in activeQuests where quest.api_category == 2 && quest.api_state == 2 {
                localCounters[id, default: 0] += 1
            }

        case .missionResult:
            for (id, quest) in activeQuests where quest.api_category == 4 && quest.api_state == 2 {
                localCounters[id, default: 0] += 1
            }

        case .createShip, .createItem, .remodelSlot:
            for (id, quest) in activeQuests where quest.api_category == 6 && quest.api_state == 2 {
                localCounters[id, default: 0] += 1
            }

        default:
            break
        }
    }

    public var sortedQuests: [QuestItemDTO] {
        activeQuests.values.sorted { lhs, rhs in
            if lhs.api_state != rhs.api_state {
                return lhs.api_state > rhs.api_state
            }
            return lhs.api_no < rhs.api_no
        }
    }
}
