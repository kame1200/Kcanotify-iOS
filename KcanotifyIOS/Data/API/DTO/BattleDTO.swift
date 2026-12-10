import Foundation

public struct FlexibleDamageValue: Decodable, Sendable {
    public let value: Int

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            self.value = intVal
        } else if let doubleVal = try? container.decode(Double.self) {
            self.value = Int(floor(doubleVal))
        } else {
            self.value = 0
        }
    }
}

public struct BattleDataDTO: Decodable, Sendable {
    public let api_deck_id: Int?
    public let api_formation: [Int]?
    public let api_ship_ke: [Int]?
    public let api_ship_lv: [Int]?
    public let api_f_nowhps: [Int]?
    public let api_f_maxhps: [Int]?
    public let api_e_nowhps: [Int]?
    public let api_e_maxhps: [Int]?
    public let api_f_nowhps_combined: [Int]?
    public let api_f_maxhps_combined: [Int]?

    public let api_air_base_injection: AirBattleStageDTO?
    public let api_injection_kouku: AirBattleStageDTO?
    public let api_air_base_attack: [AirBattleStageDTO]?
    public let api_kouku: AirBattleStageDTO?
    public let api_kouku2: AirBattleStageDTO?
    public let api_support_info: SupportAttackDTO?

    public let api_opening_taisen: HougekiStageDTO?
    public let api_opening_atack: RaigekiStageDTO?

    public let api_hougeki1: HougekiStageDTO?
    public let api_hougeki2: HougekiStageDTO?
    public let api_hougeki3: HougekiStageDTO?

    public let api_raigeki: RaigekiStageDTO?

    public let api_hougeki: HougekiStageDTO?
    public let api_n_hougeki1: HougekiStageDTO?
    public let api_n_hougeki2: HougekiStageDTO?
}

public struct AirBattleStageDTO: Decodable, Sendable {
    public let api_stage1: Stage1DTO?
    public let api_stage3: Stage3DTO?
    public let api_stage3_combined: Stage3DTO?

    public struct Stage1DTO: Decodable, Sendable {
        public let api_disp_seiku: Int?
        public let api_f_count: Int?
        public let api_f_lostcount: Int?
        public let api_e_count: Int?
        public let api_e_lostcount: Int?
    }

    public struct Stage3DTO: Decodable, Sendable {
        public let api_fdam: [FlexibleDamageValue]?
        public let api_edam: [FlexibleDamageValue]?
    }
}

public struct SupportAttackDTO: Decodable, Sendable {
    public let api_support_airatack: SupportAirDTO?
    public let api_support_hourai: SupportHouraiDTO?

    public struct SupportAirDTO: Decodable, Sendable {
        public let api_stage3: AirBattleStageDTO.Stage3DTO?
    }

    public struct SupportHouraiDTO: Decodable, Sendable {
        public let api_damage: [FlexibleDamageValue]?
    }
}

public struct HougekiStageDTO: Decodable, Sendable {
    public let api_at_eflag: [Int]?
    public let api_at_list: [Int]?
    public let api_df_list: [[Int]]?
    public let api_damage: [[FlexibleDamageValue]]?
}

public struct RaigekiStageDTO: Decodable, Sendable {
    public let api_fdam: [FlexibleDamageValue]?
    public let api_edam: [FlexibleDamageValue]?
    public let api_fydam: [FlexibleDamageValue]?
}

public struct BattleResultDTO: Decodable, Sendable {
    public let api_win_rank: String?
    public let api_get_exp: Int?
    public let api_mvp: Int?
    public let api_mvp_combined: Int?
    public let api_quest_name: String?
    public let api_enemy_info: EnemyInfoDTO?
    public let api_get_ship: GetShipDTO?

    public struct EnemyInfoDTO: Decodable, Sendable {
        public let api_deck_name: String?
    }

    public struct GetShipDTO: Decodable, Sendable {
        public let api_ship_id: Int?
        public let api_ship_name: String?
    }
}
