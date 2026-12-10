import Foundation
import Observation

/// アプリ全体の依存関係コンテナ（全機能統合版）
@MainActor
@Observable
public final class AppContainer {
    public let trafficBridge: TrafficBridge
    public let browserController: BrowserController
    public let masterDataRepository: MasterDataRepository
    public let gameStateStore: GameStateStore
    public let fleetCalculator: FleetCalculator
    public let timerEngine: TimerEngine
    public let battlePredictor: BattlePredictor
    public let questTracker: QuestTracker
    public let deckBuilderExporter: DeckBuilderExporter

    public private(set) var recentEndpoints: [String] = []
    private var pipelineTask: Task<Void, Never>?

    public init() {
        self.trafficBridge = TrafficBridge()
        self.browserController = BrowserController()
        let masterRepo = MasterDataRepository()
        self.masterDataRepository = masterRepo
        let store = GameStateStore(masterRepo: masterRepo)
        self.gameStateStore = store
        self.fleetCalculator = FleetCalculator()
        self.timerEngine = TimerEngine()
        self.battlePredictor = BattlePredictor()
        self.questTracker = QuestTracker()
        self.deckBuilderExporter = DeckBuilderExporter()

        store.onParsedEndpoint = { [weak self] endpoint, packet in
            guard let self else { return }
            self.battlePredictor.process(
                endpoint: endpoint,
                packet: packet,
                store: self.gameStateStore,
                masterRepo: self.masterDataRepository
            )
            self.questTracker.process(endpoint: endpoint, packet: packet)

            let timers = self.timerEngine.activeTimers(
                from: self.gameStateStore,
                masterRepo: self.masterDataRepository
            )
            LocalNotificationManager.shared.syncNotifications(timers: timers)
            LiveActivityManager.shared.updateClosestTimer(timers.first)
        }

        startTrafficPipeline()
    }

    private func startTrafficPipeline() {
        let source: any KanColleTrafficSource = trafficBridge
        pipelineTask = Task { [weak self] in
            await LocalNotificationManager.shared.requestAuthorization()
            for await packet in source.packetStream {
                guard let self else { break }
                self.gameStateStore.ingest(packet: packet)

                let entry = "[\(Self.formatTime(packet.timestamp))] \(packet.endpoint)"
                self.recentEndpoints.insert(entry, at: 0)
                if self.recentEndpoints.count > 30 {
                    self.recentEndpoints.removeLast()
                }
            }
        }
    }

    private static func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}
