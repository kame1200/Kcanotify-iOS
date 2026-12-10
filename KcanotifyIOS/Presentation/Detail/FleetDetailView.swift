import SwiftUI

public struct FleetDetailView: View {
    @Bindable var container: AppContainer
    @State private var selectedDeckId: Int = 1
    @Environment(\.dismiss) private var dismiss

    public init(container: AppContainer) {
        self.container = container
    }

    public var body: some View {
        NavigationStack {
            let store = container.gameStateStore
            let ships = store.ships(inDeck: selectedDeckId)
            let summary = container.fleetCalculator.calculate(
                ships: ships,
                ownedSlotItems: store.ownedSlotItems,
                masterRepo: container.masterDataRepository,
                admiralLevel: store.admiral?.api_level ?? 1
            )

            List {
                Section {
                    Picker("艦隊選択", selection: $selectedDeckId) {
                        ForEach(1...4, id: \.self) { id in
                            Text("第\(id)艦隊").tag(id)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("制空値: \(summary.minFighterPower) 〜 \(summary.maxFighterPower) (素:\(summary.baseFighterPower))")
                            Spacer()
                            Text("速力: \(summary.speedLabel)")
                        }
                        HStack {
                            Text(String(format: "33式索敵 [係数1: %.1f / 2: %.1f / 3: %.1f / 4: %.1f]",
                                        summary.losFormula33[1] ?? 0,
                                        summary.losFormula33[2] ?? 0,
                                        summary.losFormula33[3] ?? 0,
                                        summary.losFormula33[4] ?? 0))
                        }
                        HStack {
                            Text(String(format: "平均Lv: %.1f", summary.averageLevel))
                            Spacer()
                            Text("ドラム缶: \(summary.drumCount) / 大発系: \(summary.daihatsuCount)")
                        }
                    }
                    .font(.caption.monospacedDigit())

                    if summary.hasHeavilyDamagedShip {
                        Label("大破艦が含まれています！出撃注意", systemImage: "exclamationmark.octagon.fill")
                            .font(.caption.bold())
                            .foregroundStyle(.red)
                    } else if summary.hasUnsuppliedShip {
                        Label("未補給の艦娘がいます", systemImage: "fuelpump.exclamationmark.fill")
                            .font(.caption.bold())
                            .foregroundStyle(.orange)
                    }
                }

                Section("所属艦娘 (\(ships.count)隻)") {
                    if ships.isEmpty {
                        Text("艦隊データ未取得（母港へ移動してください）")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(ships) { ship in
                            shipRow(ship)
                        }
                    }
                }
            }
            .navigationTitle("艦隊詳細編成")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }

    private func shipRow(_ ship: OwnedShipDTO) -> some View {
        let masterRepo = container.masterDataRepository
        let name = masterRepo.shipName(for: ship.api_ship_id)
        let stype = masterRepo.shipTypeName(for: ship.api_ship_id)
        let equips = container.gameStateStore.equips(for: ship)

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(name)
                    .font(.headline)
                Text("[\(stype)] Lv.\(ship.api_lv)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("cond \(ship.api_cond)")
                    .font(.caption.monospacedDigit().bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(condColor(ship.api_cond).opacity(0.25), in: Capsule())
                    .foregroundStyle(condColor(ship.api_cond))
            }

            HStack(spacing: 8) {
                ProgressView(value: ship.hpRatio)
                    .tint(ship.isHeavilyDamaged ? .red : (ship.isModeratelyDamaged ? .orange : .green))
                Text("HP \(ship.api_nowhp)/\(ship.api_maxhp)")
                    .font(.caption2.monospacedDigit())
            }

            ForEach(Array(equips.enumerated()), id: \.offset) { idx, ownedItem in
                let itemName = masterRepo.slotItemName(for: ownedItem.api_slotitem_id)
                let slotCount = idx < ship.api_onslot.count ? ship.api_onslot[idx] : 0
                HStack(spacing: 6) {
                    Text("・\(itemName)")
                        .font(.caption)
                    if let lv = ownedItem.api_level, lv > 0 {
                        Text("★+\(lv)")
                            .font(.caption2.bold())
                            .foregroundStyle(.cyan)
                    }
                    if let alv = ownedItem.api_alv, alv > 0 {
                        Text("熟練\(alv)")
                            .font(.caption2)
                            .foregroundStyle(.yellow)
                    }
                    Spacer()
                    if slotCount > 0 {
                        Text("[\(slotCount)]")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func condColor(_ cond: Int) -> Color {
        if cond >= 50 { return .yellow }
        if cond >= 40 { return .green }
        if cond >= 30 { return .orange }
        return .red
    }
}
