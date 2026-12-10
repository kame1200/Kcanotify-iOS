import Foundation

public struct Start2DataDTO: Decodable, Sendable {
    public let api_mst_ship: [MasterShipDTO]
    public let api_mst_stype: [MasterShipTypeDTO]
    public let api_mst_slotitem: [MasterSlotItemDTO]
    public let api_mst_slotitem_equiptype: [MasterEquipTypeDTO]
    public let api_mst_mission: [MasterMissionDTO]?
}

public struct MasterShipDTO: Codable, Identifiable, Sendable {
    public let api_id: Int
    public let api_sortno: Int?
    public let api_name: String
    public let api_yomi: String?
    public let api_stype: Int
    public let api_ctype: Int?
    public let api_afterlv: Int?
    public let api_aftershipid: String?
    public let api_fuel_max: Int?
    public let api_bull_max: Int?
    public let api_soku: Int?

    public var id: Int { api_id }
}

public struct MasterShipTypeDTO: Codable, Identifiable, Sendable {
    public let api_id: Int
    public let api_name: String

    public var id: Int { api_id }
}

public struct MasterSlotItemDTO: Codable, Identifiable, Sendable {
    public let api_id: Int
    public let api_sortno: Int?
    public let api_name: String
    public let api_type: [Int]
    public let api_taik: Int?
    public let api_souk: Int?
    public let api_houg: Int?
    public let api_raig: Int?
    public let api_soku: Int?
    public let api_baku: Int?
    public let api_tyku: Int?
    public let api_tais: Int?
    public let api_houm: Int?
    public let api_houk: Int?
    public let api_saku: Int?
    public let api_leng: Int?

    public var id: Int { api_id }
    public var categoryId: Int { api_type.count > 2 ? api_type[2] : 0 }
    public var iconId: Int { api_type.count > 3 ? api_type[3] : 0 }
}

public struct MasterEquipTypeDTO: Codable, Identifiable, Sendable {
    public let api_id: Int
    public let api_name: String

    public var id: Int { api_id }
}

public struct MasterMissionDTO: Codable, Identifiable, Sendable {
    public let api_id: Int
    public let api_disp_no: String?
    public let api_maparea_id: Int
    public let api_name: String
    public let api_time: Int
    public let api_deck_num: Int?

    public var id: Int { api_id }
}

public struct RequireInfoDTO: Decodable, Sendable {
    public let api_slot_item: [OwnedSlotItemDTO]
    public let api_kdock: [KDockDTO]?
}

public struct KDockDTO: Codable, Identifiable, Sendable {
    public let api_id: Int
    public let api_state: Int
    public let api_created_ship_id: Int
    public let api_complete_time: Int64

    public var id: Int { api_id }
}

public struct PortDataDTO: Decodable, Sendable {
    public let api_basic: BasicAdmiralDTO
    public let api_ship: [OwnedShipDTO]
    public let api_ndock: [NDockDTO]
    public let api_deck_port: [DeckPortDTO]
    public let api_material: [MaterialDTO]
    public let api_combined_flag: Int?
}

public struct BasicAdmiralDTO: Codable, Sendable {
    public let api_member_id: String
    public let api_nickname: String
    public let api_level: Int
    public let api_max_chara: Int
    public let api_max_slotitem: Int
    public let api_medals: Int?
}

public struct MaterialDTO: Codable, Sendable {
    public let api_id: Int
    public let api_value: Int
}

public struct OwnedShipDTO: Codable, Identifiable, Sendable {
    public let api_id: Int
    public let api_ship_id: Int
    public let api_lv: Int
    public let api_exp: [Int]
    public let api_nowhp: Int
    public let api_maxhp: Int
    public let api_soku: Int
    public let api_leng: Int
    public let api_slot: [Int]
    public let api_onslot: [Int]
    public let api_slot_ex: Int
    public let api_fuel: Int
    public let api_bull: Int
    public let api_slotnum: Int
    public let api_ndock_time: Int64
    public let api_cond: Int
    public let api_karyoku: [Int]
    public let api_raisou: [Int]
    public let api_taiku: [Int]
    public let api_soukou: [Int]
    public let api_kaihi: [Int]
    public let api_taisen: [Int]
    public let api_sakuteki: [Int]
    public let api_lucky: [Int]
    public let api_locked: Int

    public var id: Int { api_id }

    public var hpRatio: Double {
        guard api_maxhp > 0 else { return 0 }
        return Double(api_nowhp) / Double(api_maxhp)
    }

    public var isHeavilyDamaged: Bool {
        api_nowhp > 0 && (api_nowhp * 4 <= api_maxhp)
    }

    public var isModeratelyDamaged: Bool {
        !isHeavilyDamaged && (api_nowhp * 2 <= api_maxhp)
    }
}

public struct OwnedSlotItemDTO: Codable, Identifiable, Sendable {
    public let api_id: Int
    public let api_slotitem_id: Int
    public let api_locked: Int
    public let api_level: Int?
    public let api_alv: Int?

    public var id: Int { api_id }
}

public struct DeckPortDTO: Codable, Identifiable, Sendable {
    public let api_id: Int
    public let api_name: String
    public let api_mission: [Int64]
    public let api_ship: [Int]

    public var id: Int { api_id }

    public var missionState: Int {
        api_mission.count > 0 ? Int(api_mission[0]) : 0
    }

    public var missionId: Int {
        api_mission.count > 1 ? Int(api_mission[1]) : 0
    }

    public var missionCompleteDate: Date? {
        guard api_mission.count > 2, api_mission[2] > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(api_mission[2]) / 1000.0)
    }
}

public struct NDockDTO: Codable, Identifiable, Sendable {
    public let api_id: Int
    public let api_state: Int
    public let api_ship_id: Int
    public let api_complete_time: Int64

    public var id: Int { api_id }

    public var completeDate: Date? {
        guard api_state == 1, api_complete_time > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(api_complete_time) / 1000.0)
    }
}

public struct ShipDeckUpdateDTO: Decodable, Sendable {
    public let api_ship_data: [OwnedShipDTO]
    public let api_deck_data: [DeckPortDTO]
}

public struct Ship3UpdateDTO: Decodable, Sendable {
    public let api_ship_data: [OwnedShipDTO]
    public let api_deck_data: [DeckPortDTO]
}

public struct HokyuChargeDTO: Decodable, Sendable {
    public let api_ship: [ChargedShipPatchDTO]
    public let api_material: [Int]
}

public struct ChargedShipPatchDTO: Decodable, Sendable {
    public let api_id: Int
    public let api_fuel: Int
    public let api_bull: Int
    public let api_onslot: [Int]
}

public struct MissionStartDTO: Decodable, Sendable {
    public let api_complatetime: Int64
}

public struct PresetSelectDTO: Decodable, Sendable {
    public let api_id: Int
    public let api_name: String
    public let api_ship: [Int]
}

public struct SlotSetUpdateDTO: Decodable, Sendable {
    public let api_ship_data: OwnedShipDTO?
}
