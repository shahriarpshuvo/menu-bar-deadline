import AppKit
import UserNotifications

@MainActor
final class Notifier: NSObject, TimerNotifying, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()
    private let speaker: Speaker
    private let finishSound = NSSound(named: "Glass")

    init(speaker: Speaker) {
        self.speaker = speaker
        super.init()
        center.delegate = self
    }

    func schedule(_ timer: TaskTimer) {
        cancel(timer.id)
        let remaining = timer.endDate.timeIntervalSinceNow
        guard remaining > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = timer.name
        content.body = "Time is up."
        let request = UNNotificationRequest(
            identifier: timer.id.uuidString,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: remaining, repeats: false)
        )
        center.requestAuthorization(options: [.alert]) { _, _ in }
        center.add(request)
    }

    func cancel(_ id: UUID) {
        center.removePendingNotificationRequests(withIdentifiers: [id.uuidString])
        center.removeDeliveredNotifications(withIdentifiers: [id.uuidString, "\(id.uuidString)-reminder"])
    }

    func remind(_ timer: TaskTimer, remaining: TimeInterval) {
        let left = "\(TimeText.spoken(remaining)) left"
        let content = UNMutableNotificationContent()
        content.title = timer.name
        content.body = left.prefix(1).uppercased() + left.dropFirst() + "."
        center.add(UNNotificationRequest(
            identifier: "\(timer.id.uuidString)-reminder", content: content, trigger: nil
        ))
        speaker.say("\(timer.name). \(left).", after: NSSound(named: "Tink"))
    }

    func finish(_ timer: TaskTimer) {
        speaker.say("\(timer.name). Time is up.", after: finishSound)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list])
    }
}
