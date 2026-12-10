import SwiftUI

public struct FloatingFairyHUD: View {
    @Bindable var container: AppContainer
    @Binding var selectedSheet: ActiveHUDSheet?

    @State private var isExpanded: Bool = false
    @State private var selectedDeckId: Int = 1
    @State private var losCoefficient: Int = 1
    @State private var dragOffset: CGSize = .zero
    @State private var basePosition: CGPoint = CGPoint(x: 70, y: 120)

    public init(container: AppContainer, selectedSheet: Binding<ActiveHUDSheet?>) {
        self.container = container
        self._selectedSheet = selectedSheet
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                if isExpanded {
                    expandedPanel
                        .position(
                            x: min(max(basePosition.x + dragOffset.width, 175), geo.size.width - 175),
                            y: min(max(basePosition.y + dragOffset.height, 140), geo.size.height - 140)
                        )
                } else {
                    fairyButton
                        .position(
                            x: min(max(basePosition.x + dragOffset.width, 32), geo.size.width - 32),
                            y: min(max(basePosition.y + dragOffset.height, 44), geo.size.height - 44)
                        )
                }
            }
            .gesture(
                DragGesture()
                    .onChanged { value in
                        dragOffset = value.translation
                    }
                    .onEnded { value in
                        basePosition.x += value.translation.width
                        basePosition.y += value.translation.height
                        dragOffset = .zero
                    }
            )
        }
    }

    private var fairyButton: some View {
        let timers = container.timerEngine.activeTimers(
            from: container.gameStateStore,
            masterRepo: container.masterDataRepository
        )
        let nearest = timers.first

        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                isExpanded = true
            }
        } label: {
            HStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 34, height: 34)
                    Image(systemName: "sparkles")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                }

                if let nearest {
                    Text(nearest.formattedRemaining(at: container.timerEngine.now))
                        .font(.caption2.monospacedDigit().bold())
                        .foregroundStyle(.white)
                        .padding(.trailing, 6)
                }
            }
            .padding(4)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(.cyan.opacity(0.6), lineWidth: 1.2))
            .shadow(color: .black.opacity(0.45), radius: 6, y: 3)
        }
    }

    private var expandedPanel: some View {
        let store = container.gameStateStore
        let ships = store.ships(inDeck: selectedDeckId)
        let summary = container.fleetCalculator.calculate(
            ships: ships,
            ownedSlotItems: store.ownedSlotItems,
            masterRepo: container.masterDataRepository,
            admiralLevel: store.admiral?.api_level ?? 1
        )
        let timers = container.timerEngine.activeTimers(
            from: store,
            masterRepo: container.masterDataRepository
        )

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(store.admiral?.api_nickname ?? "未接続", systemImage: "anchor")
                    .font(.caption.bold())
                    .foregroundStyle(.cyan)
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        isExpanded = false
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .font(.title3)
                }
            }

            HStack(spacing: 10) {
                resourceBadge("燃", store.resources.fuel, .green)
                resourceBadge("弾", store.resources.ammo, .orange)
                resourceBadge("鋼", store.resources.steel, .gray)
                resourceBadge("ボ", store.resources.bauxite, .brown)
                resourceBadge("バ", store.resources.instantRepair, .pink)
            }
            .font(.caption2.monospacedDigit())

            Divider().background(.white.opacity(0.2))

            HStack(spacing: 6) {
                ForEach(1...4, id: \.self) { id in
                    Button("第\(id)") {
                        selectedDeckId = id
                    }
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(selectedDeckId == id ? Color.cyan : Color.white.opacity(0.1), in: Capsule())
                    .foregroundStyle(selectedDeckId == id ? .black : .white)
                }
                Spacer()
                Button("係数\(losCoefficient)") {
                    losCoefficient = (losCoefficient % 4) + 1
                }
                .font(.caption2.monospacedDigit())
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 4))
            }

            HStack(spacing: 12) {
                Text("制空: \(summary.minFighterPower)~\(summary.maxFighterPower)")
                Text(String(format: "索敵(33): %.1f", summary.losFormula33[losCoefficient] ?? 0))
                Text(summary.speedLabel)
            }
            .font(.caption2.monospacedDigit().bold())
            .foregroundStyle(.white)

            if !timers.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(timers.prefix(3)) { timer in
                        HStack {
                            Text(timer.title)
                                .lineLimit(1)
                            Spacer()
                            Text(timer.formattedRemaining(at: container.timerEngine.now))
                                .monospacedDigit()
                                .foregroundStyle(.yellow)
                        }
                        .font(.caption2)
                    }
                }
                .padding(6)
                .background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
            }

            HStack(spacing: 8) {
                hudNavButton("艦隊詳細", icon: "shield.lefthalf.filled") { selectedSheet = .fleetDetail }
                hudNavButton("戦闘予測", icon: "burst.fill") { selectedSheet = .battlePrediction }
                hudNavButton("任務", icon: "checklist") { selectedSheet = .quests }
                hudNavButton("ツール", icon: "wrench.and.screwdriver.fill") { selectedSheet = .tools }
            }
        }
        .padding(12)
        .frame(width: 330)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.25), lineWidth: 1))
        .shadow(color: .black.opacity(0.6), radius: 12, y: 6)
    }

    private func resourceBadge(_ label: String, _ value: Int, _ color: Color) -> some View {
        HStack(spacing: 2) {
            Text(label).foregroundStyle(color).bold()
            Text("\(value)").foregroundStyle(.white)
        }
    }

    private func hudNavButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.caption)
                Text(title).font(.system(size: 10, weight: .medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            .foregroundStyle(.white)
        }
    }
}

public enum ActiveHUDSheet: String, Identifiable {
    case fleetDetail
    case battlePrediction
    case quests
    case tools

    public var id: String { rawValue }
}
