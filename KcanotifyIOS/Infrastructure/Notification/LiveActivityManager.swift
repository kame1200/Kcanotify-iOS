import ActivityKit
import Foundation
import OSLog

public struct KanColleTimerAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var title: String
        public var categoryName: String
        public var targetDate: Date
    }

    public var timerId: String
}

@MainActor
public final class LiveActivityManager {
    public static let shared = LiveActivityManager()
    private let logger = Logger(subsystem: "com.kcanotify.ios", category: "LiveActivity")

    private init() {}

    public func updateClosestTimer(_ timer: ActiveTimerItem?) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        Task {
            for activity in Activity<KanColleTimerAttributes>.activities {
                if timer == nil || activity.attributes.timerId != timer?.id {
                    await activity.end(nil, dismissalPolicy: .immediate)
                }
            }

            guard let timer, timer.targetDate > Date() else { return }

            let state = KanColleTimerAttributes.ContentState(
                title: timer.title,
                categoryName: timer.category.rawValue,
                targetDate: timer.targetDate
            )

            if let existing = Activity<KanColleTimerAttributes>.activities.first(where: { $0.attributes.timerId == timer.id }) {
                await existing.update(ActivityContent(state: state, staleDate: timer.targetDate))
            } else {
                let attributes = KanColleTimerAttributes(timerId: timer.id)
                do {
                    _ = try Activity.request(
                        attributes: attributes,
                        content: ActivityContent(state: state, staleDate: timer.targetDate),
                        pushType: nil
                    )
                } catch {
                    logger.error("Failed to start Live Activity: \(error.localizedDescription)")
                }
            }
        }
    }
}
