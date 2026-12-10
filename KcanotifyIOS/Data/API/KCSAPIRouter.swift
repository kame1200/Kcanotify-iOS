import Foundation

public enum KCSAPIEndpoint: Equatable, Sendable {
    case start2GetData
    case memberRequireInfo
    case port
    case shipDeck
    case ship3
    case slotItem
    case henseiChange
    case henseiPresetSelect
    case kaisouSlotset
    case hokyuCharge
    case nyukyoStart
    case nyukyoSpeedChange
    case missionStart
    case missionResult
    case mapStart
    case mapNext
    case sortieBattle
    case sortieBattleResult
    case midnightBattle
    case combinedBattle(subpath: String)
    case questList
    case questClearItemGet
    case createShip
    case createItem
    case remodelSlot
    case unknown(String)

    public init(path: String) {
        let normalized = path.hasPrefix("/kcsapi/")
            ? String(path.dropFirst("/kcsapi/".count))
            : path

        switch normalized {
        case "api_start2/getData": self = .start2GetData
        case "api_get_member/require_info": self = .memberRequireInfo
        case "api_port/port": self = .port
        case "api_get_member/ship_deck": self = .shipDeck
        case "api_get_member/ship3": self = .ship3
        case "api_get_member/slot_item": self = .slotItem
        case "api_req_hensei/change": self = .henseiChange
        case "api_req_hensei/preset_select": self = .henseiPresetSelect
        case "api_req_kaisou/slotset": self = .kaisouSlotset
        case "api_req_hokyu/charge": self = .hokyuCharge
        case "api_req_nyukyo/start": self = .nyukyoStart
        case "api_req_nyukyo/speedchange": self = .nyukyoSpeedChange
        case "api_req_mission/start": self = .missionStart
        case "api_req_mission/result": self = .missionResult
        case "api_req_map/start": self = .mapStart
        case "api_req_map/next": self = .mapNext
        case "api_req_sortie/battle", "api_req_sortie/airbattle", "api_req_sortie/ld_airbattle", "api_req_sortie/night_to_day":
            self = .sortieBattle
        case "api_req_sortie/battleresult", "api_req_combined_battle/battleresult":
            self = .sortieBattleResult
        case "api_req_battle_midnight/battle", "api_req_battle_midnight/sp_midnight":
            self = .midnightBattle
        case let p where p.hasPrefix("api_req_combined_battle/"):
            self = .combinedBattle(subpath: p)
        case "api_get_member/questlist": self = .questList
        case "api_req_quest/clearitemget": self = .questClearItemGet
        case "api_req_kousyou/createship": self = .createShip
        case "api_req_kousyou/createitem": self = .createItem
        case "api_req_kousyou/remodel_slot": self = .remodelSlot
        default:
            self = .unknown(normalized)
        }
    }
}
