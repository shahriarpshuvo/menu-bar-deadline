import Foundation
import Observation

@MainActor
protocol TimerNotifying {
    func schedule(_ timer: TaskTimer)
    func cancel(_ id: UUID)
    func remind(_ timer: TaskTimer, remaining: TimeInterval)
    func finish(_ timer: TaskTimer)
}

@MainActor
@Observable
final class TimerStore {
    private var records: [TaskTimer] = []
    private(set) var syncError: String?
    private(set) var now = Date()
    private(set) var menuTitle = ""
    private(set) var active: TaskTimer?
    private(set) var saveError: String?

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private let notifier: TimerNotifying?
    @ObservationIgnored private let cloud: CloudFolder?
    @ObservationIgnored private var isSyncing = false
    @ObservationIgnored private var lastSync = Date.distantPast
    @ObservationIgnored private var ticker: Timer?
    @ObservationIgnored private var activity: NSObjectProtocol?

    static let syncKey = "syncEnabled"

    var timers: [TaskTimer] { records.filter { $0.deletedAt == nil } }

    nonisolated static var defaultURL: URL {
        URL.applicationSupportDirectory.appending(path: "Deadline/timers.json")
    }

    init(fileURL: URL = TimerStore.defaultURL, notifier: TimerNotifying? = nil, cloud: CloudFolder? = nil) {
        self.fileURL = fileURL
        self.notifier = notifier
        self.cloud = cloud
        load()
        refresh()
    }

    var sorted: [TaskTimer] {
        timers.sorted {
            let (first, second) = ($0.isDone(at: now), $1.isDone(at: now))
            if first != second { return second }
            return first ? $0.endDate > $1.endDate : $0.remaining(at: now) < $1.remaining(at: now)
        }
    }

    var summary: String {
        let running = timers.filter { $0.isRunning(at: now) }.count
        let paused = timers.filter { $0.isPaused && !$0.isDone(at: now) }.count
        let done = timers.count - running - paused
        let parts = [(running, "running"), (paused, "paused"), (done, "done")]
            .filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }
        return parts.isEmpty ? "Nothing due" : parts.joined(separator: ", ")
    }

    func startTicking() {
        guard ticker == nil else { return }
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep,
            reason: "Live countdown in the menu bar"
        )
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.refresh()
                if self.now.timeIntervalSince(self.lastSync) >= 5 { self.startSync() }
            }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }

    func refresh(at date: Date = Date()) {
        let previous = now
        now = date
        for timer in timers {
            if timer.finished(from: previous, to: date) {
                notifier?.finish(timer)
            } else if timer.needsReminder(from: previous, to: date) {
                notifier?.remind(timer, remaining: timer.remaining(at: date))
            }
        }
        updateActive()
    }

    func add(_ draft: Draft) {
        refresh()
        var timer = TaskTimer(
            id: UUID(), name: draft.name, icon: draft.icon, color: draft.color, duration: 0,
            endDate: now, activatedAt: now, reminderMinutes: draft.reminderMinutes
        )
        timer.apply(draft.schedule, at: now)
        timer.updatedAt = now
        records.append(timer)
        commit(timer)
    }

    func update(_ id: UUID, _ draft: Draft) {
        change(id) { timer, now in
            timer.name = draft.name
            timer.icon = draft.icon
            timer.color = draft.color
            timer.reminderMinutes = draft.reminderMinutes
            if timer.schedule != draft.schedule {
                timer.apply(draft.schedule, at: now)
            }
        }
    }

    func activate(_ id: UUID) {
        change(id) { timer, now in
            guard !timer.isDone(at: now) else { return }
            if let remaining = timer.pausedRemaining {
                timer.endDate = now.addingTimeInterval(remaining)
                timer.pausedRemaining = nil
            }
            timer.isQuiet = nil
            timer.activatedAt = now
        }
    }

    func pause(_ id: UUID) {
        change(id) { timer, now in
            guard timer.isRunning(at: now) else { return }
            if timer.isDeadline {
                timer.isQuiet = true
            } else {
                timer.pausedRemaining = timer.remaining(at: now)
            }
        }
    }

    func restart(_ id: UUID) {
        change(id) { timer, now in
            guard !timer.isDeadline else { return }
            timer.apply(timer.schedule, at: now)
            timer.activatedAt = now
        }
    }

    func delete(_ id: UUID) {
        change(id) { timer, now in timer.deletedAt = now }
    }

    func startSync() {
        guard UserDefaults.standard.bool(forKey: Self.syncKey) else {
            syncError = nil
            return
        }
        Task { await sync() }
    }

    func sync() async {
        guard let cloud, !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }
        lastSync = Date()
        do {
            let incoming = try await cloud.sync(records)
            merge(incoming)
            if syncError != nil { syncError = nil }
        } catch {
            syncError = error.localizedDescription
        }
    }

    private func merge(_ incoming: [TaskTimer]) {
        var changed = false
        for timer in incoming {
            if let index = records.firstIndex(where: { $0.id == timer.id }) {
                guard records[index].version < timer.version else { continue }
                records[index] = timer
            } else {
                records.append(timer)
            }
            changed = true
            updateNotification(for: timer)
        }
        guard changed else { return }
        save()
        updateActive()
    }

    private func change(_ id: UUID, _ edit: (inout TaskTimer, Date) -> Void) {
        refresh()
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        let original = records[index]
        edit(&records[index], now)
        guard records[index] != original else { return }
        records[index].updatedAt = max(now, original.version.addingTimeInterval(0.001))
        commit(records[index])
    }

    private func updateNotification(for timer: TaskTimer) {
        if timer.deletedAt == nil, timer.pausedRemaining == nil, !timer.isDone(at: now) {
            notifier?.schedule(timer)
        } else {
            notifier?.cancel(timer.id)
        }
    }

    private func commit(_ timer: TaskTimer) {
        updateNotification(for: timer)
        save()
        updateActive()
        if ticker != nil { startSync() }
    }

    private func updateActive() {
        let next = timers.filter { $0.isRunning(at: now) }
            .max { ($0.activatedAt ?? .distantPast) < ($1.activatedAt ?? .distantPast) }
        if next != active { active = next }
        let title = next.map { TimeText.short($0.remaining(at: now)) } ?? ""
        if title != menuTitle { menuTitle = title }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        do {
            records = try JSONDecoder().decode([TaskTimer].self, from: data)
        } catch {
            let backup = fileURL.deletingPathExtension()
                .appendingPathExtension("unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: fileURL, to: backup)
            saveError = "Saved tasks could not be read. A backup was kept."
        }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try JSONEncoder().encode(records).write(to: fileURL, options: .atomic)
            saveError = nil
        } catch {
            saveError = "Tasks could not be saved: \(error.localizedDescription)"
        }
    }
}
