import SwiftUI

public struct QuestListView: View {
    @Bindable var container: AppContainer
    @Environment(\.dismiss) private var dismiss

    public init(container: AppContainer) {
        self.container = container
    }

    public var body: some View {
        NavigationStack {
            let quests = container.questTracker.sortedQuests

            List {
                if quests.isEmpty {
                    ContentUnavailableView(
                        "受注中の任務データがありません",
                        systemImage: "checklist",
                        description: Text("ゲーム内で「任務」画面を開くと自動的に一覧と進捗が同期されます。")
                    )
                } else {
                    ForEach(quests) { quest in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(categoryLabel(quest.api_category))
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(categoryColor(quest.api_category), in: RoundedRectangle(cornerRadius: 4))
                                    .foregroundStyle(.white)

                                Text(quest.api_title)
                                    .font(.subheadline.bold())

                                Spacer()

                                Text(progressText(quest))
                                    .font(.caption.bold())
                                    .foregroundStyle(quest.api_state == 3 ? .green : .cyan)
                            }

                            Text(quest.api_detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            if let count = container.questTracker.localCounters[quest.api_no], count > 0 {
                                Text("今セッション中の該当カウント: +\(count)")
                                    .font(.caption2.bold())
                                    .foregroundStyle(.yellow)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("任務トラッカー (\(quests.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }

    private func categoryLabel(_ cat: Int) -> String {
        switch cat {
        case 1: return "編成"
        case 2: return "出撃"
        case 3: return "演習"
        case 4: return "遠征"
        case 5: return "補給/入渠"
        case 6: return "工廠"
        case 7: return "改装"
        default: return "他"
        }
    }

    private func categoryColor(_ cat: Int) -> Color {
        switch cat {
        case 1: return .green
        case 2: return .red
        case 3: return .mint
        case 4: return .teal
        case 5: return .yellow
        case 6: return .brown
        case 7: return .purple
        default: return .gray
        }
    }

    private func progressText(_ quest: QuestItemDTO) -> String {
        if quest.api_state == 3 { return "達成!" }
        switch quest.api_progress_flag {
        case 2: return "80%以上"
        case 1: return "50%以上"
        default: return "遂行中"
        }
    }
}
