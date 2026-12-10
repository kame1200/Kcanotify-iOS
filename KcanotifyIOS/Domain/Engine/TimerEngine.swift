import Foundation
import Observation

public struct ActiveTimerItem: Identifiable, Equatable, Sendable {
    public enum Category: String, Sendable {
        case expedition = "遠征"
        case repairDock = "入渠"
        case fatigue = "疲労回復"
        case anchorageRepair = "泊地修理"
    }

    public let id: String
    public let category: Category
    public let title: String
    public let targetDate: Date

    public func remainingSeconds(at now: Date) -> TimeInterval {
        max(0, targetDate.timeIntervalSince(now))
    }

    public func formattedRemaining(at now: Date) -> String {
        let sec = Int(remainingSeconds(at: now))
        if sec <= 0 { return "完了" }
        let h = sec / 3600
        let m = (sec % 3600) / 60
        let s = sec % 60
        if h > 0 {
            return String(format: "%02d:%02d:%02d", h, m, s)
        } else {
            return String(format: "%02d:%02d", m, s)
        }
    }
}

@MainActor
@Observable
public final class TimerEngine {
    public var now: Date = Date()
    public var targetCond: Int = 49

    private var tickerTask: Task<Void, Never>?

    public init() {
        startTicking()
    }

    private func startTicking() {
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self else { break }
                self.now = Date()
            }
        }
    }

    public func activeTimers(
        from store: GameStateStore,
        masterRepo: MasterDataRepository
    ) -> [ActiveTimerItem] {
        var list: [ActiveTimerItem] = []

        for deck in store.decks where deck.missionState == 1 {
            if let completeDate = deck.missionCompleteDate {
                let missionName = masterRepo.missionName(for: deck.missionId)
                list.append(ActiveTimerItem(
                    id: "exp_\(deck.api_id)",
                    category: .expedition,
                    title: "第\(deck.api_id)艦隊: \(missionName)",
                    targetDate: completeDate
                ))
            }
        }

        for dock in store.ndocks where dock.api_state == 1 {
            if let completeDate = dock.completeDate {
                let shipName: String
                if let ship = store.ownedShips[dock.api_ship_id] {
                    shipName = masterRepo.shipName(for: ship.api_ship_id)
                } else {
                    shipName = "Dock #\(dock.api_id)"
                }
                list.append(ActiveTimerItem(
                    id: "ndock_\(dock.api_id)",
                    category: .repairDock,
                    title: "ドック\(dock.api_id): \(shipName)",
                    targetDate: completeDate
                ))
            }
        }

        let deck1Ships = store.ships(inDeck: 1)
        if let lowestCond = deck1Ships.map(\.api_cond).min(), lowestCond < targetCond {
            let diff = targetCond - lowestCond
            let cycles = Int(ceil(Double(diff) / 3.0))
            let recoveryDate = store.fatigueRecoveryReferenceDate.addingTimeInterval(TimeInterval(cycles * 180))
            if recoveryDate > now {
                list.append(ActiveTimerItem(
                    id: "fatigue_deck1",
                    category: .fatigue,
                    title: "第1艦隊 疲労回復 (cond \(lowestCond)→\(targetCond))",
                    targetDate: recoveryDate
                ))
            }
        }

        if let flagship = deck1Ships.first,
           let masterFlag = masterRepo.ships[flagship.api_ship_id],
           (masterFlag.api_stype == 19 || masterFlag.api_id == 958),
           deck1Ships.contains(where: { $0.api_nowhp < $0.api_maxhp && !$0.isHeavilyDamaged && !$0.isModeratelyDamaged }),
           let start = store.anchorageRepairStartDate {
            let elapsed = now.timeIntervalSince(start)
            let cycleCount = floor(elapsed / 1200.0) + 1.0
            let nextTick = start.addingTimeInterval(cycleCount * 1200.0)
            list.append(ActiveTimerItem(
                id: "anchorage_repair",
                category: .anchorageRepair,
                title: "泊地修理 (20分判定)",
                targetDate: nextTick
            ))
        }

        return list.sorted { $0.targetDate < $1.targetDate }
    }
}
