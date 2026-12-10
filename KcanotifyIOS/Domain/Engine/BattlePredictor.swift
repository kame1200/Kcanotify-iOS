import Foundation
import Observation

public struct PredictedShipStatus: Identifiable, Equatable, Sendable {
    public let id: String
    public let index: Int
    public let isFriend: Bool
    public let isEscort: Bool
    public let shipName: String
    public let startHP: Int
    public let predictedEndHP: Int
    public let maxHP: Int
    public let totalDamageDealt: Int
    public let hasDamecon: Bool

    public var isSunk: Bool { predictedEndHP <= 0 }
    public var isHeavilyDamaged: Bool {
        predictedEndHP > 0 && (predictedEndHP * 4 <= maxHP)
    }
    public var isModeratelyDamaged: Bool {
        !isHeavilyDamaged && (predictedEndHP * 2 <= maxHP)
    }
    public var hpRatio: Double {
        guard maxHP > 0 else { return 0 }
        return Double(max(0, predictedEndHP)) / Double(maxHP)
    }
}

public struct BattlePredictionSnapshot: Equatable, Sendable {
    public let timestamp: Date
    public let airControlLabel: String
    public let formationLabel: String
    public let predictedRank: String
    public let friendShips: [PredictedShipStatus]
    public let escortShips: [PredictedShipStatus]
    public let enemyShips: [PredictedShipStatus]
    public let mvpCandidateIndex: Int?
    public var confirmedRank: String?
    public var droppedShipName: String?

    public var heavilyDamagedFriends: [PredictedShipStatus] {
        (friendShips + escortShips).filter { $0.isHeavilyDamaged && !$0.hasDamecon }
    }
}

@MainActor
@Observable
public final class BattlePredictor {
    public private(set) var currentPrediction: BattlePredictionSnapshot?
    public private(set) var hasActiveHeavyDamageWarning: Bool = false

    private let decoder = SVDataDecoder()

    public init() {}

    public func process(
        endpoint: KCSAPIEndpoint,
        packet: RawAPIPacket,
        store: GameStateStore,
        masterRepo: MasterDataRepository
    ) {
        switch endpoint {
        case .sortieBattle, .combinedBattle:
            if let dto = try? decoder.decode(BattleDataDTO.self, from: packet.responseText) {
                let snapshot = evaluateBattle(dto: dto, isMidnightContinuation: false, store: store, masterRepo: masterRepo)
                self.currentPrediction = snapshot
                self.hasActiveHeavyDamageWarning = !snapshot.heavilyDamagedFriends.isEmpty
            }

        case .midnightBattle:
            if let dto = try? decoder.decode(BattleDataDTO.self, from: packet.responseText) {
                let snapshot = evaluateBattle(dto: dto, isMidnightContinuation: true, store: store, masterRepo: masterRepo)
                self.currentPrediction = snapshot
                self.hasActiveHeavyDamageWarning = !snapshot.heavilyDamagedFriends.isEmpty
            }

        case .sortieBattleResult:
            if let resultDTO = try? decoder.decode(BattleResultDTO.self, from: packet.responseText),
               var existing = currentPrediction {
                existing.confirmedRank = resultDTO.api_win_rank
                existing.droppedShipName = resultDTO.api_get_ship?.api_ship_name
                self.currentPrediction = existing
            }

        case .port:
            self.currentPrediction = nil
            self.hasActiveHeavyDamageWarning = false

        case .mapStart, .mapNext:
            let deckId = store.activeSortieDeckId
            let hasHeavy = store.ships(inDeck: deckId).contains { ship in
                ship.isHeavilyDamaged && !hasDamageControlItem(ship: ship, store: store, masterRepo: masterRepo)
            }
            if hasHeavy {
                self.hasActiveHeavyDamageWarning = true
            }

        default:
            break
        }
    }

    public func dismissHeavyDamageWarning() {
        hasActiveHeavyDamageWarning = false
    }

    private func evaluateBattle(
        dto: BattleDataDTO,
        isMidnightContinuation: Bool,
        store: GameStateStore,
        masterRepo: MasterDataRepository
    ) -> BattlePredictionSnapshot {
        let deckId = dto.api_deck_id ?? store.activeSortieDeckId
        let ownedFriendShips = store.ships(inDeck: deckId)
        let ownedEscortShips = store.combinedFlag > 0 ? store.ships(inDeck: 2) : []

        var fStartHPs = normalizeHPArray(dto.api_f_nowhps)
        let fMaxHPs = normalizeHPArray(dto.api_f_maxhps)
        var eStartHPs = normalizeHPArray(dto.api_e_nowhps)
        let eMaxHPs = normalizeHPArray(dto.api_e_maxhps)
        var fEscortStartHPs = normalizeHPArray(dto.api_f_nowhps_combined)
        let fEscortMaxHPs = normalizeHPArray(dto.api_f_maxhps_combined)

        if isMidnightContinuation, let prev = currentPrediction {
            if prev.friendShips.count == fStartHPs.count {
                fStartHPs = prev.friendShips.map(\.predictedEndHP)
            }
            if prev.enemyShips.count == eStartHPs.count {
                eStartHPs = prev.enemyShips.map(\.predictedEndHP)
            }
            if !prev.escortShips.isEmpty && prev.escortShips.count == fEscortStartHPs.count {
                fEscortStartHPs = prev.escortShips.map(\.predictedEndHP)
            }
        }

        var fCurrentHPs = fStartHPs
        var eCurrentHPs = eStartHPs
        var fEscortCurrentHPs = fEscortStartHPs
        var fDamageDealt = Array(repeating: 0, count: max(fStartHPs.count, 7))

        let airStages = [dto.api_air_base_injection, dto.api_injection_kouku, dto.api_kouku, dto.api_kouku2].compactMap { $0 }
            + (dto.api_air_base_attack ?? [])
        for stage in airStages {
            applySingleArrayDamage(stage.api_stage3?.api_fdam, to: &fCurrentHPs)
            applySingleArrayDamage(stage.api_stage3?.api_edam, to: &eCurrentHPs)
            applySingleArrayDamage(stage.api_stage3_combined?.api_fdam, to: &fEscortCurrentHPs)
        }

        applySingleArrayDamage(dto.api_support_info?.api_support_airatack?.api_stage3?.api_edam, to: &eCurrentHPs)
        applySingleArrayDamage(dto.api_support_info?.api_support_hourai?.api_damage, to: &eCurrentHPs)

        applyHougeki(dto.api_opening_taisen, fHPs: &fCurrentHPs, eHPs: &eCurrentHPs, fDealt: &fDamageDealt)
        applyRaigeki(dto.api_opening_atack, fHPs: &fCurrentHPs, eHPs: &eCurrentHPs, fDealt: &fDamageDealt)

        let hougekiStages = [dto.api_hougeki1, dto.api_hougeki2, dto.api_hougeki3, dto.api_hougeki, dto.api_n_hougeki1, dto.api_n_hougeki2]
        for stage in hougekiStages {
            applyHougeki(stage, fHPs: &fCurrentHPs, eHPs: &eCurrentHPs, fDealt: &fDamageDealt)
        }

        applyRaigeki(dto.api_raigeki, fHPs: &fCurrentHPs, eHPs: &eCurrentHPs, fDealt: &fDamageDealt)

        var friendStatuses: [PredictedShipStatus] = []
        for idx in fStartHPs.indices {
            let owned = idx < ownedFriendShips.count ? ownedFriendShips[idx] : nil
            let hasDamecon = owned.map { hasDamageControlItem(ship: $0, store: store, masterRepo: masterRepo) } ?? false
            var finalHP = max(0, fCurrentHPs[idx])
            if finalHP == 0 && hasDamecon {
                finalHP = max(1, Int(Double(fMaxHPs[safe: idx] ?? 1) * 0.2))
            }
            let name = owned.map { masterRepo.shipName(for: $0.api_ship_id) } ?? "味方\(idx + 1)番艦"
            friendStatuses.append(PredictedShipStatus(
                id: "f_\(idx)", index: idx, isFriend: true, isEscort: false, shipName: name,
                startHP: fStartHPs[idx], predictedEndHP: finalHP, maxHP: fMaxHPs[safe: idx] ?? fStartHPs[idx],
                totalDamageDealt: fDamageDealt[safe: idx] ?? 0, hasDamecon: hasDamecon
            ))
        }

        var escortStatuses: [PredictedShipStatus] = []
        for idx in fEscortStartHPs.indices {
            let owned = idx < ownedEscortShips.count ? ownedEscortShips[idx] : nil
            let hasDamecon = owned.map { hasDamageControlItem(ship: $0, store: store, masterRepo: masterRepo) } ?? false
            var finalHP = max(0, fEscortCurrentHPs[idx])
            if finalHP == 0 && hasDamecon {
                finalHP = max(1, Int(Double(fEscortMaxHPs[safe: idx] ?? 1) * 0.2))
            }
            let name = owned.map { masterRepo.shipName(for: $0.api_ship_id) } ?? "護衛\(idx + 1)番艦"
            escortStatuses.append(PredictedShipStatus(
                id: "fe_\(idx)", index: idx, isFriend: true, isEscort: true, shipName: name,
                startHP: fEscortStartHPs[idx], predictedEndHP: finalHP, maxHP: fEscortMaxHPs[safe: idx] ?? fEscortStartHPs[idx],
                totalDamageDealt: 0, hasDamecon: hasDamecon
            ))
        }

        let enemyMasterIds = normalizeHPArray(dto.api_ship_ke)
        var enemyStatuses: [PredictedShipStatus] = []
        for idx in eStartHPs.indices {
            let mstId = enemyMasterIds[safe: idx] ?? 0
            let name = mstId > 0 ? masterRepo.shipName(for: mstId) : "敵\(idx + 1)番艦"
            enemyStatuses.append(PredictedShipStatus(
                id: "e_\(idx)", index: idx, isFriend: false, isEscort: false, shipName: name,
                startHP: eStartHPs[idx], predictedEndHP: max(0, eCurrentHPs[idx]), maxHP: eMaxHPs[safe: idx] ?? eStartHPs[idx],
                totalDamageDealt: 0, hasDamecon: false
            ))
        }

        let rank = calculateWinRank(friends: friendStatuses + escortStatuses, enemies: enemyStatuses)
        let mvpIdx = friendStatuses.max(by: { $0.totalDamageDealt < $1.totalDamageDealt })?.index

        return BattlePredictionSnapshot(
            timestamp: Date(),
            airControlLabel: Self.airControlName(dto.api_kouku?.api_stage1?.api_disp_seiku),
            formationLabel: Self.formationName(dto.api_formation?.first),
            predictedRank: rank,
            friendShips: friendStatuses,
            escortShips: escortStatuses,
            enemyShips: enemyStatuses,
            mvpCandidateIndex: mvpIdx
        )
    }

    private func normalizeHPArray(_ raw: [Int]?) -> [Int] {
        guard let raw, !raw.isEmpty else { return [] }
        return raw.first == -1 ? Array(raw.dropFirst()) : raw
    }

    private func applySingleArrayDamage(_ rawDam: [FlexibleDamageValue]?, to targetHPs: inout [Int]) {
        guard let rawDam, !rawDam.isEmpty else { return }
        let offset = (rawDam.first?.value == -1) ? 1 : 0
        for i in offset..<rawDam.count {
            let targetIdx = i - offset
            if targetIdx < targetHPs.count {
                targetHPs[targetIdx] = max(0, targetHPs[targetIdx] - max(0, rawDam[i].value))
            }
        }
    }

    private func applyHougeki(
        _ stage: HougekiStageDTO?,
        fHPs: inout [Int],
        eHPs: inout [Int],
        fDealt: inout [Int]
    ) {
        guard let stage, let atList = stage.api_at_list, let dfList = stage.api_df_list, let damList = stage.api_damage else {
            return
        }

        let startIdx = (atList.first == -1) ? 1 : 0
        let eflags = stage.api_at_eflag

        for i in startIdx..<atList.count {
            let attackerRaw = atList[i]
            let targets = dfList[safe: i] ?? []
            let damages = damList[safe: i] ?? []
            let isEnemyAttack: Bool
            if let eflags, i < eflags.count {
                isEnemyAttack = (eflags[i] == 1)
            } else {
                isEnemyAttack = attackerRaw >= 7
            }

            let attackerIdx = (attackerRaw - 1) % 6
            for (tPos, targetRaw) in targets.enumerated() where targetRaw > 0 {
                let dmg = max(0, damages[safe: tPos]?.value ?? 0)
                let targetIdx = (targetRaw - 1) % 6
                if isEnemyAttack {
                    if targetIdx < fHPs.count { fHPs[targetIdx] = max(0, fHPs[targetIdx] - dmg) }
                } else {
                    if targetIdx < eHPs.count { eHPs[targetIdx] = max(0, eHPs[targetIdx] - dmg) }
                    if attackerIdx >= 0 && attackerIdx < fDealt.count { fDealt[attackerIdx] += dmg }
                }
            }
        }
    }

    private func applyRaigeki(
        _ stage: RaigekiStageDTO?,
        fHPs: inout [Int],
        eHPs: inout [Int],
        fDealt: inout [Int]
    ) {
        guard let stage else { return }
        applySingleArrayDamage(stage.api_fdam, to: &fHPs)
        applySingleArrayDamage(stage.api_edam, to: &eHPs)
        if let fydam = stage.api_fydam {
            let offset = (fydam.first?.value == -1) ? 1 : 0
            for i in offset..<fydam.count {
                let idx = i - offset
                if idx < fDealt.count { fDealt[idx] += max(0, fydam[i].value) }
            }
        }
    }

    private func calculateWinRank(friends: [PredictedShipStatus], enemies: [PredictedShipStatus]) -> String {
        let friendSunk = friends.filter(\.isSunk).count
        let enemyTotal = enemies.count
        let enemySunk = enemies.filter(\.isSunk).count
        let enemyFlagshipSunk = enemies.first?.isSunk ?? false

        let friendStartSum = max(1, friends.reduce(0) { $0 + $1.startHP })
        let friendLostSum = friends.reduce(0) { $0 + max(0, $1.startHP - $1.predictedEndHP) }
        let enemyStartSum = max(1, enemies.reduce(0) { $0 + $1.startHP })
        let enemyLostSum = enemies.reduce(0) { $0 + max(0, $1.startHP - $1.predictedEndHP) }

        let friendDamageRate = Double(friendLostSum) / Double(friendStartSum)
        let enemyDamageRate = Double(enemyLostSum) / Double(enemyStartSum)

        if friendSunk == 0 && enemySunk == enemyTotal && enemyTotal > 0 {
            return friendLostSum == 0 ? "SS" : "S"
        }
        if friendSunk == 0 && enemyTotal >= 2 && enemySunk >= Int(floor(Double(enemyTotal) * 2.0 / 3.0)) {
            return "A"
        }
        if enemyFlagshipSunk && friendSunk < enemySunk { return "B" }
        if enemyDamageRate > friendDamageRate * 2.5 && enemyDamageRate > 0 { return "B" }
        if enemyDamageRate > friendDamageRate * 0.9 && enemyDamageRate > 0 { return "C" }
        return friendSunk > 0 ? "E" : "D"
    }

    private func hasDamageControlItem(ship: OwnedShipDTO, store: GameStateStore, masterRepo: MasterDataRepository) -> Bool {
        store.equips(for: ship).contains { owned in
            masterRepo.slotItems[owned.api_slotitem_id]?.categoryId == 23
        }
    }

    private static func airControlName(_ code: Int?) -> String {
        switch code {
        case 1: return "制空権確保"
        case 2: return "航空優勢"
        case 0: return "航空互角"
        case 3: return "航空劣勢"
        case 4: return "制空権喪失"
        default: return "-"
        }
    }

    private static func formationName(_ code: Int?) -> String {
        switch code {
        case 1: return "単縦陣"
        case 2: return "複縦陣"
        case 3: return "輪形陣"
        case 4: return "梯形陣"
        case 5: return "単横陣"
        case 6: return "警戒陣"
        default: return "陣形不明"
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
