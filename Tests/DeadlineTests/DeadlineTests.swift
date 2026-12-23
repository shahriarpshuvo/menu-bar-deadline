import XCTest
@testable import Deadline

@MainActor
private final class Recorder: TimerNotifying {
    var events: [String] = []
    func schedule(_ timer: TaskTimer) {}
    func cancel(_ id: UUID) {}
    func remind(_ timer: TaskTimer, remaining: TimeInterval) { events.append(TimeText.spoken(remaining)) }
    func finish(_ timer: TaskTimer) { events.append("done") }
}

private extension TimerStore {
    func add(name: String, icon: String, color: TimerColor, duration: TimeInterval) {
        add(Draft(name: name, icon: icon, color: color, schedule: .timer(duration)))
    }

    func update(_ id: UUID, name: String, icon: String, color: TimerColor, duration: TimeInterval) {
        update(id, Draft(name: name, icon: icon, color: color, schedule: .timer(duration)))
    }
}

@MainActor
final class DeadlineTests: XCTestCase {
    private var url: URL!

    override func setUp() async throws {
        url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/timers.json")
    }

    func testTimeText() {
        XCTAssertEqual(TimeText.short(42 * 3600), "42h")
        XCTAssertEqual(TimeText.short(42 * 3600 - 61), "41h 59m")
        XCTAssertEqual(TimeText.short(3599), "1h")
        XCTAssertEqual(TimeText.short(59), "59s")
        XCTAssertEqual(TimeText.full(42 * 3600), "42h 0m 0s")
        XCTAssertEqual(TimeText.full(42 * 3600 - 1), "41h 59m 59s")
        XCTAssertEqual(TimeText.full(65), "1m 5s")
    }

    func testAddSortFinishAndTitle() {
        let store = TimerStore(fileURL: url)
        store.add(name: "Long", icon: "hourglass", color: .blue, duration: 42 * 3600)
        XCTAssertEqual(store.menuTitle, "42h")
        store.add(name: "Short", icon: "book", color: .red, duration: 600)
        XCTAssertEqual(store.sorted.map(\.name), ["Short", "Long"])
        store.refresh(at: Date().addingTimeInterval(601))
        XCTAssertEqual(store.sorted.map(\.name), ["Long", "Short"])
        XCTAssertTrue(store.sorted[1].isDone(at: store.now))
        store.refresh(at: Date().addingTimeInterval(43 * 3600))
        XCTAssertEqual(store.menuTitle, "")
    }

    func testEditRestartDeletePersist() {
        let store = TimerStore(fileURL: url)
        store.add(name: "A", icon: "hourglass", color: .blue, duration: 600)
        let original = store.timers[0]
        store.update(original.id, name: "B", icon: "book", color: .pink, duration: 600)
        XCTAssertEqual(store.timers[0].endDate, original.endDate)
        XCTAssertEqual(store.timers[0].name, "B")
        store.update(original.id, name: "B", icon: "book", color: .pink, duration: 1200)
        XCTAssertGreaterThan(store.timers[0].endDate, original.endDate)
        let before = store.timers[0].endDate
        store.restart(original.id)
        XCTAssertGreaterThan(store.timers[0].endDate, before)
        XCTAssertEqual(TimerStore(fileURL: url).timers.map(\.name), ["B"])
        store.delete(original.id)
        XCTAssertTrue(TimerStore(fileURL: url).timers.isEmpty)
    }

    func testRemindersAndFinishFireOnce() {
        let recorder = Recorder()
        let store = TimerStore(fileURL: url, notifier: recorder)
        store.add(name: "A", icon: "hourglass", color: .blue, duration: 3 * 3600)
        let start = store.now
        XCTAssertEqual(recorder.events, [])
        for second in stride(from: 1.0, through: 3 * 3600 + 5, by: 1) {
            store.refresh(at: start.addingTimeInterval(second))
        }
        XCTAssertEqual(recorder.events, [
            "2 hours", "1 hour 45 minutes", "1 hour 30 minutes", "1 hour 15 minutes", "1 hour",
            "45 minutes", "40 minutes", "30 minutes", "20 minutes", "10 minutes", "done",
        ])
    }

    func testAutomaticReminderIntervals() {
        XCTAssertEqual(TaskTimer.automaticReminder(for: 42 * 3600), 60)
        XCTAssertEqual(TaskTimer.automaticReminder(for: 3600), 15)
        XCTAssertEqual(TaskTimer.automaticReminder(for: 1800), 10)
        XCTAssertEqual(TaskTimer.automaticReminder(for: 300), 0)
        XCTAssertEqual(TaskTimer.automaticReminder(for: 100 * 3600), 240)
    }

    func testPauseAndActivate() {
        let recorder = Recorder()
        let store = TimerStore(fileURL: url, notifier: recorder)
        store.add(name: "A", icon: "hourglass", color: .blue, duration: 3 * 3600)
        store.add(name: "B", icon: "book", color: .red, duration: 600)
        let (a, b) = (store.timers[0].id, store.timers[1].id)
        XCTAssertEqual(store.active?.id, b)
        store.activate(a)
        XCTAssertEqual(store.active?.id, a)
        store.pause(a)
        XCTAssertEqual(store.active?.id, b)
        let left = store.timers[0].remaining(at: store.now)
        store.refresh(at: Date().addingTimeInterval(9 * 3600))
        XCTAssertEqual(store.timers[0].remaining(at: store.now), left)
        XCTAssertEqual(recorder.events, ["done"])
        XCTAssertNil(store.active)
        XCTAssertTrue(TimerStore(fileURL: url).timers[0].isPaused)
        store.activate(a)
        XCTAssertEqual(store.timers[0].remaining(at: store.now), left, accuracy: 0.01)
        XCTAssertEqual(store.active?.id, a)
    }

    func testDeadlineStaysFixed() {
        let recorder = Recorder()
        let store = TimerStore(fileURL: url, notifier: recorder)
        let due = Date().addingTimeInterval(42 * 60)
        var draft = Draft(name: "Report", icon: "book", color: .red, schedule: .deadline(due), reminderMinutes: 15)
        store.add(draft)
        let id = store.timers[0].id
        draft.name = "Final report"
        store.update(id, draft)
        store.restart(id)
        XCTAssertEqual(store.timers[0].endDate, due)
        XCTAssertEqual(store.menuTitle, "42m")
        store.pause(id)
        XCTAssertNil(store.active)
        store.refresh(at: due.addingTimeInterval(-600))
        XCTAssertEqual(store.timers[0].remaining(at: store.now), 600, accuracy: 0.01)
        XCTAssertEqual(recorder.events, [])
        store.refresh(at: due)
        XCTAssertEqual(recorder.events, ["done"])
        XCTAssertEqual(TimerStore(fileURL: url).timers[0].endDate, due)
    }

    func testLongTimesUseDays() {
        XCTAssertEqual(TimeText.short(30 * 86400), "30d")
        XCTAssertEqual(TimeText.full(30 * 86400 + 3660), "30d 1h 1m")
        XCTAssertEqual(TimeText.spoken(5 * 86400 + 3600), "5 days 1 hour")
    }

    func testSyncBetweenTwoMacs() async throws {
        let shared = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: shared, withIntermediateDirectories: true)
        let cloud = CloudFolder(parent: shared)
        let first = TimerStore(fileURL: shared.appending(path: "first.json"), cloud: cloud)
        let second = TimerStore(fileURL: shared.appending(path: "second.json"), cloud: cloud)
        first.add(name: "A", icon: "hourglass", color: .blue, duration: 42 * 3600)
        let id = first.timers[0].id
        await first.sync()
        await second.sync()
        XCTAssertEqual(second.timers, first.timers)

        second.update(id, name: "B", icon: "book", color: .red, duration: 42 * 3600)
        second.pause(id)
        first.add(name: "C", icon: "book", color: .red, duration: 600)
        await second.sync()
        await first.sync()
        await second.sync()
        XCTAssertEqual(Set(first.timers.map(\.name)), ["B", "C"])
        XCTAssertEqual(first.timers.map(\.id).count, second.timers.count)
        XCTAssertTrue(first.timers[0].isPaused)

        first.delete(id)
        await second.sync()
        await first.sync()
        await second.sync()
        await first.sync()
        XCTAssertEqual(second.timers.map(\.name), ["C"])
        XCTAssertEqual(first.timers.map(\.name), ["C"])
    }

    func testSyncReportsMissingFolder() async {
        let store = TimerStore(fileURL: url, cloud: CloudFolder(parent: url.appending(path: "missing")))
        await store.sync()
        XCTAssertNotNil(store.syncError)
    }

    func testUnreadableFileIsKept() throws {
        let folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: url)
        let store = TimerStore(fileURL: url)
        XCTAssertNotNil(store.saveError)
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        XCTAssertTrue(files.contains { $0.contains("unreadable") })
    }
}
