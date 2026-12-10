import SwiftUI

public struct MainBrowserView: View {
    @Bindable var container: AppContainer
    @State private var selectedSheet: ActiveHUDSheet?

    public init(container: AppContainer) {
        self.container = container
    }

    public var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                if container.browserController.isLoading {
                    ProgressView(value: container.browserController.estimatedProgress)
                        .progressViewStyle(.linear)
                        .tint(.cyan)
                }

                KCWebView(
                    trafficBridge: container.trafficBridge,
                    controller: container.browserController
                )
                .ignoresSafeArea(edges: .bottom)
            }

            FloatingFairyHUD(container: container, selectedSheet: $selectedSheet)

            if container.battlePredictor.hasActiveHeavyDamageWarning,
               let prediction = container.battlePredictor.currentPrediction,
               !prediction.heavilyDamagedFriends.isEmpty {
                HeavyDamageAlertOverlay(
                    heavilyDamagedShips: prediction.heavilyDamagedFriends,
                    onDismiss: {
                        container.battlePredictor.dismissHeavyDamageWarning()
                    }
                )
            }
        }
        .statusBarHidden(true)
        .sheet(item: $selectedSheet) { sheet in
            switch sheet {
            case .fleetDetail:
                FleetDetailView(container: container)
            case .battlePrediction:
                BattlePredictionView(container: container)
            case .quests:
                QuestListView(container: container)
            case .tools:
                ToolsView(container: container)
            }
        }
    }
}
