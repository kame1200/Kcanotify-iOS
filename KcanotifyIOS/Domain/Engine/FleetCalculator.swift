import Foundation

public struct FleetSummary: Equatable, Sendable {
    public let baseFighterPower: Int
    public let minFighterPower: Int
    public let maxFighterPower: Int
    public let losFormula33: [Int: Double]
    public let speedLabel: String
    public let averageLevel: Double
    public let drumCount: Int
    public let daihatsuCount: Int
    public let hasUnsuppliedShip: Bool
    public let hasHeavilyDamagedShip: Bool
}

public struct FleetCalculator: Sendable {
    private static let proficiencyInternalRange: [(min: Double, max: Double)] = [
        (0, 9), (10, 24), (25, 39), (40, 54), (55, 69), (70, 84), (85, 99), (100, 120)
    ]
    private static let fighterStageBonus: [Int] = [0, 0, 2, 5, 9, 14, 14, 22]
    private static let seaplaneBomberStageBonus: [Int] = [0, 0, 1, 1, 1, 3, 3, 6]

    public init() {}

    @MainActor
    public func calculate(
        ships: [OwnedShipDTO],
        ownedSlotItems: [Int: OwnedSlotItemDTO],
        masterRepo: MasterDataRepository,
        admiralLevel: Int
    ) -> FleetSummary {
        guard !ships.isEmpty else {
            return FleetSummary(
                baseFighterPower: 0, minFighterPower: 0, maxFighterPower: 0,
                losFormula33: [1: 0, 2: 0, 3: 0, 4: 0], speedLabel: "-",
                averageLevel: 0, drumCount: 0, daihatsuCount: 0,
                hasUnsuppliedShip: false, hasHeavilyDamagedShip: false
            )
        }

        var baseFP = 0
        var minFP = 0
        var maxFP = 0
        var drumCount = 0
        var daihatsuCount = 0
        var minSpeed = 99
        var totalLv = 0
        var hasUnsupplied = false
        var hasHeavyDamage = false

        var shipBaseLoSSum: Double = 0
        var equipLoSSum: [Int: Double] = [1: 0, 2: 0, 3: 0, 4: 0]

        for ship in ships {
            totalLv += ship.api_lv
            minSpeed = min(minSpeed, ship.api_soku)

            if ship.isHeavilyDamaged { hasHeavyDamage = true }
            if let masterShip = masterRepo.ships[ship.api_ship_id] {
                if ship.api_fuel < (masterShip.api_fuel_max ?? 0) || ship.api_bull < (masterShip.api_bull_max ?? 0) {
                    hasUnsupplied = true
                }
            }

            var slotIds = ship.api_slot
            if ship.api_slot_ex > 0 { slotIds.append(ship.api_slot_ex) }

            for (index, itemUid) in slotIds.enumerated() where itemUid > 0 {
                guard let ownedItem = ownedSlotItems[itemUid],
                      let masterItem = masterRepo.slotItems[ownedItem.api_slotitem_id] else {
                    continue
                }

                let catId = masterItem.categoryId
                let slotSize = index < ship.api_onslot.count ? ship.api_onslot[index] : 0
                let alv = min(max(ownedItem.api_alv ?? 0, 0), 7)
                let remodelLv = Double(ownedItem.api_level ?? 0)

                if catId == 30 { drumCount += 1 }
                if catId == 24 || catId == 46 { daihatsuCount += 1 }

                if Self.isAirCombatCategory(catId), slotSize > 0 {
                    let aa = Double(masterItem.api_tyku ?? 0)
                    let remodelBonus = (catId == 6 || catId == 45) ? (0.2 * remodelLv) : (catId == 7 ? 0.25 * remodelLv : 0.0)
                    let baseVal = (aa + remodelBonus) * sqrt(Double(slotSize))
                    baseFP += Int(floor(baseVal))

                    let internal = Self.proficiencyInternalRange[alv]
                    let stageBonus = Self.stageBonus(categoryId: catId, alv: alv)
                    minFP += Int(floor(baseVal + sqrt(internal.min / 10.0) + Double(stageBonus)))
                    maxFP += Int(floor(baseVal + sqrt(internal.max / 10.0) + Double(stageBonus)))
                }

                let itemLoS = Double(masterItem.api_saku ?? 0)
                let losMultiplier = Self.losCategoryMultiplier(catId)
                let losRemodelBonus = Self.losRemodelMultiplier(catId) * sqrt(remodelLv)
                let weightedEquipLoS = losMultiplier * (itemLoS + losRemodelBonus)

                for cn in 1...4 {
                    equipLoSSum[cn, default: 0] += Double(cn) * weightedEquipLoS
                }
            }

            var rawEquipLoS = 0
            for itemUid in slotIds where itemUid > 0 {
                if let ownedItem = ownedSlotItems[itemUid],
                   let masterItem = masterRepo.slotItems[ownedItem.api_slotitem_id] {
                    rawEquipLoS += (masterItem.api_saku ?? 0)
                }
            }
            let nakedLoS = max(0, (ship.api_sakuteki.first ?? 0) - rawEquipLoS)
            shipBaseLoSSum += sqrt(Double(nakedLoS))
        }

        let hqPenalty = ceil(0.4 * Double(admiralLevel))
        let countBonus = 2.0 * Double(6 - ships.count)
        var finalLoS: [Int: Double] = [:]
        for cn in 1...4 {
            let val = (equipLoSSum[cn] ?? 0) + shipBaseLoSSum - hqPenalty + countBonus
            finalLoS[cn] = (val * 100).rounded() / 100.0
        }

        return FleetSummary(
            baseFighterPower: baseFP,
            minFighterPower: minFP,
            maxFighterPower: maxFP,
            losFormula33: finalLoS,
            speedLabel: Self.speedName(for: minSpeed),
            averageLevel: Double(totalLv) / Double(ships.count),
            drumCount: drumCount,
            daihatsuCount: daihatsuCount,
            hasUnsuppliedShip: hasUnsupplied,
            hasHeavilyDamagedShip: hasHeavyDamage
        )
    }

    private static func isAirCombatCategory(_ catId: Int) -> Bool {
        [6, 7, 8, 11, 45, 56, 57].contains(catId)
    }

    private static func stageBonus(categoryId: Int, alv: Int) -> Int {
        switch categoryId {
        case 6, 45: return fighterStageBonus[alv]
        case 11: return seaplaneBomberStageBonus[alv]
        default: return 0
        }
    }

    private static func losCategoryMultiplier(_ catId: Int) -> Double {
        switch catId {
        case 8: return 0.8
        case 9: return 1.0
        case 10: return 1.2
        case 11: return 1.1
        case 12, 13: return 0.6
        default: return 0.6
        }
    }

    private static func losRemodelMultiplier(_ catId: Int) -> Double {
        switch catId {
        case 10: return 1.2
        case 11: return 1.15
        case 9: return 1.2
        case 12: return 1.25
        case 13: return 1.4
        default: return 0.0
        }
    }

    private static func speedName(for soku: Int) -> String {
        switch soku {
        case 20: return "最速"
        case 15: return "高速+"
        case 10: return "高速"
        case 5: return "低速"
        default: return "陸上"
        }
    }
}
