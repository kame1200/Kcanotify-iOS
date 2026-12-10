import SwiftUI
import UIKit

public struct ToolsView: View {
    @Bindable var container: AppContainer
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: ToolTab = .exportAndStats
    @State private var searchText: String = ""
    @State private var copiedBanner: Bool = false

    @State private var currentLevel: Int = 50
    @State private var targetLevel: Int = 99
    @State private var expPerSortie: Int = 1200

    public enum ToolTab: String, CaseIterable, Identifiable {
        case exportAndStats = "外部連携/計算"
        case shipList = "艦娘一覧"
        case equipList = "装備一覧"
        case akashiArsenal = "明石改修表"
        public var id: String { rawValue }
    }

    public init(container: AppContainer) {
        self.container = container
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("ツール選択", selection: $selectedTab) {
                    ForEach(ToolTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                switch selectedTab {
                case .exportAndStats:
                    exportAndExpView
                case .shipList:
                    shipListView
                case .equipList:
                    equipListView
                case .akashiArsenal:
                    akashiView
                }
            }
            .navigationTitle("艦これユーティリティ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }

    private var exportAndExpView: some View {
        Form {
            Section("外部シミュレータ連携（制空権シミュレータ / デッキビルダー）") {
                Button {
                    let json = container.deckBuilderExporter.generateJSON(from: container.gameStateStore)
                    UIPasteboard.general.string = json
                    copiedBanner = true
                } label: {
                    Label("現在の艦隊編成JSONをクリップボードへコピー", systemImage: "doc.on.clipboard.fill")
                }

                if copiedBanner {
                    Text("コピー完了！制空権シミュレータ等の「デッキビルダー形式読込」に貼り付けできます。")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }

            Section("目標レベル EXP / 周回数計算機") {
                Stepper("現在 Lv: \(currentLevel)", value: $currentLevel, in: 1...179)
                Stepper("目標 Lv: \(targetLevel)", value: $targetLevel, in: max(currentLevel + 1, 2)...180)
                Stepper("1周あたり獲得EXP: \(expPerSortie)", value: $expPerSortie, in: 100...10000, step: 100)

                let neededExp = Self.cumulativeExp(for: targetLevel) - Self.cumulativeExp(for: currentLevel)
                let sorties = max(1, Int(ceil(Double(max(0, neededExp)) / Double(max(1, expPerSortie)))))

                HStack {
                    Text("必要経験値")
                    Spacer()
                    Text("\(max(0, neededExp)) EXP").bold().monospacedDigit()
                }
                HStack {
                    Text("必要周回数目安")
                    Spacer()
                    Text("約 \(sorties) 周").bold().foregroundStyle(.cyan).monospacedDigit()
                }
            }

            Section("ブラウザ & 通知設定") {
                Toggle("WebView消音モード", isOn: $container.browserController.isMuted)
                Toggle("遠征・入渠 1分前通知", isOn: Binding(
                    get: { LocalNotificationManager.shared.notifyOneMinuteBefore },
                    set: { LocalNotificationManager.shared.notifyOneMinuteBefore = $0 }
                ))
            }
        }
    }

    private var shipListView: some View {
        let masterRepo = container.masterDataRepository
        let allShips = container.gameStateStore.ownedShips.values
            .sorted { $0.api_lv > $1.api_lv }
            .filter { ship in
                searchText.isEmpty || masterRepo.shipName(for: ship.api_ship_id).localizedCaseInsensitiveContains(searchText)
            }

        return List(allShips) { ship in
            HStack {
                VStack(alignment: .leading) {
                    Text(masterRepo.shipName(for: ship.api_ship_id))
                        .font(.subheadline.bold())
                    Text(masterRepo.shipTypeName(for: ship.api_ship_id))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("Lv.\(ship.api_lv)")
                    .font(.subheadline.monospacedDigit().bold())
                if ship.api_locked == 1 {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .foregroundStyle(.yellow)
                }
            }
        }
        .searchable(text: $searchText, prompt: "艦娘名で検索")
    }

    private var equipListView: some View {
        let masterRepo = container.masterDataRepository
        let grouped = Dictionary(grouping: container.gameStateStore.ownedSlotItems.values, by: \.api_slotitem_id)
        let sortedKeys = grouped.keys.sorted {
            masterRepo.slotItemName(for: $0) < masterRepo.slotItemName(for: $1)
        }.filter { mstId in
            searchText.isEmpty || masterRepo.slotItemName(for: mstId).localizedCaseInsensitiveContains(searchText)
        }

        return List(sortedKeys, id: \.self) { mstId in
            let items = grouped[mstId] ?? []
            let maxRemodel = items.compactMap(\.api_level).max() ?? 0
            HStack {
                Text(masterRepo.slotItemName(for: mstId))
                    .font(.subheadline)
                Spacer()
                if maxRemodel > 0 {
                    Text("最大★+\(maxRemodel)")
                        .font(.caption.bold())
                        .foregroundStyle(.cyan)
                }
                Text("×\(items.count)")
                    .font(.subheadline.monospacedDigit().bold())
            }
        }
        .searchable(text: $searchText, prompt: "装備名で検索")
    }

    private var akashiView: some View {
        let jstWeekday = Self.currentJSTWeekdayName()
        let entries = Self.sampleAkashiEntries.filter { $0.days.contains(jstWeekday) }

        return List {
            Section("本日 (\(jstWeekday)曜日・JST) 改修可能抜粋") {
                ForEach(entries) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.equipName)
                            .font(.subheadline.bold())
                        Text("二番艦: \(entry.helperShips)")
                            .font(.caption)
                            .foregroundStyle(.cyan)
                        Text("更新先: \(entry.upgradeTarget)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private static func cumulativeExp(for level: Int) -> Int {
        if level <= 1 { return 0 }
        let l = Double(level - 1)
        return Int(50.0 * l * l + 50.0 * l)
    }

    private static func currentJSTWeekdayName() -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let weekday = cal.component(.weekday, from: Date())
        let names = ["", "日", "月", "火", "水", "木", "金", "土"]
        return names[weekday]
    }

    private struct AkashiEntry: Identifiable {
        let id = UUID()
        let equipName: String
        let helperShips: String
        let upgradeTarget: String
        let days: [String]
    }

    private static let sampleAkashiEntries: [AkashiEntry] = [
        AkashiEntry(equipName: "12.7cm連装砲A型改二", helperShips: "吹雪改二 / 白雪 / 初雪", upgradeTarget: "12.7cm連装砲A型改三(戦時改修)+高射装置", days: ["日", "月", "火", "水", "木", "金", "土"]),
        AkashiEntry(equipName: "九一式徹甲弾", helperShips: "比叡 / 霧島 / 長門 / 陸奥", upgradeTarget: "一式徹甲弾", days: ["日", "月", "水", "木", "金", "土"]),
        AkashiEntry(equipName: "零式艦戦52型", helperShips: "翔鶴 / 瑞鶴 / 大鳳", upgradeTarget: "零式艦戦52型(熟練)", days: ["日", "木", "金", "土"]),
        AkashiEntry(equipName: "大発動艇", helperShips: "あきつ丸 / 鬼怒改二 / 阿武隈改二", upgradeTarget: "大発動艇(八九式中戦車&陸戦隊)", days: ["日", "月", "火", "水", "木", "金", "土"]),
        AkashiEntry(equipName: "四式水中聴音機", helperShips: "五十鈴改二 / 夕張改二 / 時雨改二", upgradeTarget: "改修MAX運用", days: ["日", "木", "金", "土"])
    ]
}
