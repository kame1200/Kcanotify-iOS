import SwiftUI

public struct BattlePredictionView: View {
    @Bindable var container: AppContainer
    @Environment(\.dismiss) private var dismiss

    public init(container: AppContainer) {
        self.container = container
    }

    public var body: some View {
        NavigationStack {
            Group {
                if let prediction = container.battlePredictor.currentPrediction {
                    ScrollView {
                        VStack(spacing: 16) {
                            rankHeaderCard(prediction)

                            HStack(alignment: .top, spacing: 12) {
                                fleetColumn(title: "自軍艦隊", ships: prediction.friendShips, mvpIndex: prediction.mvpCandidateIndex)
                                fleetColumn(title: "敵軍艦隊", ships: prediction.enemyShips, mvpIndex: nil)
                            }

                            if !prediction.escortShips.isEmpty {
                                fleetColumn(title: "自軍護衛艦隊", ships: prediction.escortShips, mvpIndex: nil)
                            }
                        }
                        .padding()
                    }
                } else {
                    ContentUnavailableView(
                        "戦闘データ待機中",
                        systemImage: "burst",
                        description: Text("海域へ出撃し交戦が始まると、演出再生前に予測ダメージと勝敗ランクが表示されます。")
                    )
                }
            }
            .navigationTitle("戦闘結果即時予測")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }

    private func rankHeaderCard(_ prediction: BattlePredictionSnapshot) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("陣形: \(prediction.formationLabel) / 制空: \(prediction.airControlLabel)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let drop = prediction.droppedShipName {
                    Label("ドロップ確定: \(drop)", systemImage: "sparkles")
                        .font(.subheadline.bold())
                        .foregroundStyle(.yellow)
                }
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text(prediction.confirmedRank != nil ? "確定ランク" : "予測ランク")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(prediction.confirmedRank ?? prediction.predictedRank)
                    .font(.system(size: 32, weight: .black, design: .rounded))
                    .foregroundStyle(rankColor(prediction.confirmedRank ?? prediction.predictedRank))
            }
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func fleetColumn(title: String, ships: [PredictedShipStatus], mvpIndex: Int?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            ForEach(ships) { ship in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(ship.shipName)
                            .font(.caption.bold())
                            .lineLimit(1)
                        if mvpIndex == ship.index {
                            Text("MVP")
                                .font(.system(size: 9, weight: .black))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(.yellow, in: Capsule())
                                .foregroundStyle(.black)
                        }
                        Spacer()
                        Text("\(ship.predictedEndHP)/\(ship.maxHP)")
                            .font(.caption2.monospacedDigit())
                    }

                    ProgressView(value: ship.hpRatio)
                        .tint(hpColor(ship))

                    HStack {
                        Text(statusTag(ship))
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(hpColor(ship))
                        Spacer()
                        if ship.isFriend {
                            Text("与ダメ: \(ship.totalDamageDealt)")
                                .font(.system(size: 10).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(8)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func hpColor(_ ship: PredictedShipStatus) -> Color {
        if ship.isSunk { return .gray }
        if ship.isHeavilyDamaged { return .red }
        if ship.isModeratelyDamaged { return .orange }
        return .green
    }

    private func statusTag(_ ship: PredictedShipStatus) -> String {
        if ship.isSunk { return "撃沈" }
        if ship.isHeavilyDamaged { return ship.hasDamecon ? "大破(ダメコン有)" : "大破警告" }
        if ship.isModeratelyDamaged { return "中破" }
        return "健在"
    }

    private func rankColor(_ rank: String) -> Color {
        switch rank {
        case "SS", "S": return .yellow
        case "A": return .red
        case "B": return .orange
        default: return .cyan
        }
    }
}
