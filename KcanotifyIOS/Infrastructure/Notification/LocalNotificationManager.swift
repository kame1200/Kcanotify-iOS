import Foundation
import UserNotifications
import OSLog

@MainActor
public final class LocalNotificationManager {
    public static let shared = LocalNotificationManager()
    private let logger = Logger(subsystem: "com.kcanotify.ios", category: "Notifications")

    public var notifyOneMinuteBefore: Bool = true

    private init() {}

    public func requestAuthorization() async {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            logger.info("Notification permission granted: \(granted)")
        } catch {
            logger.error("Notification auth failed: \(error.localizedDescription)")
        }
    }

    public func syncNotifications(timers: [ActiveTimerItem]) {
        let center = UNUserNotificationCenter.current()
        let leadOffset: TimeInterval = notifyOneMinuteBefore ? 60.0 : 0.0

        for timer in timers where timer.category == .expedition || timer.category == .repairDock {
            let triggerDate = timer.targetDate.addingTimeInterval(-leadOffset)
            let interval = triggerDate.timeIntervalSinceNow
            guard interval > 5 else { continue }

            let content = UNMutableNotificationContent()
            content.title = "\(timer.category.rawValue)完了\(notifyOneMinuteBefore ? "まもなく" : "")"
            content.body = timer.title
            content.sound = .default

            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            let request = UNNotificationRequest(identifier: timer.id, content: content, trigger: trigger)
            center.add(request)
        }
    }
}
