import SwiftUI

enum TimerColor: String, CaseIterable, Codable, Identifiable {
    case red, orange, yellow, green, teal, blue, purple, pink

    var id: String { rawValue }
    var label: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .teal: .teal
        case .blue: .blue
        case .purple: .purple
        case .pink: .pink
        }
    }
}

enum Schedule: Equatable {
    case timer(TimeInterval)
    case deadline(Date)
}

struct Draft {
    var name: String
    var icon: String
    var color: TimerColor
    var schedule: Schedule
    var reminderMinutes: Int?
}

struct TaskTimer: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var icon: String
    var color: TimerColor
    var duration: TimeInterval
    var endDate: Date
    var pausedRemaining: TimeInterval?
    var activatedAt: Date?
    var reminderMinutes: Int?
    var hasFixedDeadline: Bool?
    var isQuiet: Bool?
    var updatedAt: Date?
    var deletedAt: Date?

    var version: Date { updatedAt ?? .distantPast }

    var isDeadline: Bool { hasFixedDeadline == true }
    var isPaused: Bool { pausedRemaining != nil || isQuiet == true }

    static func automaticReminder(for remaining: TimeInterval) -> Int {
        switch remaining / 60 {
        case 10080...: 1440
        case 4320...: 240
        case 120...: 60
        case 45...: 15
        case 10...: 10
        default: 0
        }
    }

    func remaining(at now: Date) -> TimeInterval {
        pausedRemaining ?? max(0, endDate.timeIntervalSince(now))
    }

    func isDone(at now: Date) -> Bool { pausedRemaining == nil && endDate <= now }
    func isRunning(at now: Date) -> Bool { !isPaused && endDate > now }

    func progress(at now: Date) -> Double {
        guard duration > 0 else { return 1 }
        return min(1, max(0, 1 - remaining(at: now) / duration))
    }

    func finished(from previous: Date, to now: Date) -> Bool {
        !isDone(at: previous) && isDone(at: now)
    }

    func needsReminder(from previous: Date, to now: Date) -> Bool {
        guard isRunning(at: previous), isRunning(at: now) else { return false }
        let minutes = reminderMinutes ?? Self.automaticReminder(for: remaining(at: previous))
        guard minutes > 0 else { return false }
        func step(_ date: Date) -> Double { ((remaining(at: date) - 0.01) / Double(minutes * 60)).rounded(.up) }
        return step(now) < step(previous)
    }

    mutating func apply(_ schedule: Schedule, at now: Date) {
        pausedRemaining = nil
        isQuiet = nil
        switch schedule {
        case .timer(let length):
            hasFixedDeadline = nil
            duration = length
            endDate = now.addingTimeInterval(length)
        case .deadline(let date):
            hasFixedDeadline = true
            duration = max(0, date.timeIntervalSince(now))
            endDate = date
        }
    }

    var schedule: Schedule { isDeadline ? .deadline(endDate) : .timer(duration) }
}

enum TimeText {
    private static let dayThreshold = 72 * 3600

    static func full(_ interval: TimeInterval) -> String {
        let total = Int(interval.rounded(.up))
        let (minutes, seconds) = (total % 3600 / 60, total % 60)
        if total >= dayThreshold { return "\(total / 86400)d \(total % 86400 / 3600)h \(minutes)m" }
        if total >= 3600 { return "\(total / 3600)h \(minutes)m \(seconds)s" }
        if minutes > 0 { return "\(minutes)m \(seconds)s" }
        return "\(seconds)s"
    }

    static func short(_ interval: TimeInterval) -> String {
        let seconds = Int(interval.rounded(.up))
        if seconds < 60 { return "\(seconds)s" }
        let total = (seconds + 59) / 60
        if total * 60 >= dayThreshold { return join(total / 1440, "d", total % 1440 / 60, "h") }
        return total < 60 ? "\(total)m" : join(total / 60, "h", total % 60, "m")
    }

    static func spoken(_ interval: TimeInterval) -> String {
        let total = Int((interval / 60).rounded())
        if total < 1 { return "less than a minute" }
        let parts = total * 60 >= dayThreshold
            ? [(total / 1440, "day"), (total % 1440 / 60, "hour")]
            : [(total / 60, "hour"), (total % 60, "minute")]
        return parts.filter { $0.0 > 0 }
            .map { "\($0.0) \($0.1)\($0.0 == 1 ? "" : "s")" }
            .joined(separator: " ")
    }

    private static func join(_ first: Int, _ firstUnit: String, _ second: Int, _ secondUnit: String) -> String {
        second == 0 ? "\(first)\(firstUnit)" : "\(first)\(firstUnit) \(second)\(secondUnit)"
    }
}
