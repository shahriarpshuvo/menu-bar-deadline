import SwiftUI

struct EditorView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case deadline = "Deadline"
        case timer = "Timer"

        var id: String { rawValue }
        var symbol: String { self == .deadline ? "calendar" : "timer" }
    }

    private struct IconOption: Identifiable {
        let symbol: String
        let label: String
        var id: String { symbol }
    }

    private struct TimeParts: Equatable {
        var days = ""
        var hours = ""
        var minutes = ""

        init() {}

        init(duration: TimeInterval) {
            var remaining = max(0, Int(duration / 60))
            var dayCount = 0
            let maxHours = 9999
            if remaining / 60 > maxHours {
                dayCount = min(999, (remaining / 60 - maxHours + 23) / 24)
                remaining -= dayCount * 1440
            }
            let hourCount = min(maxHours, remaining / 60)
            remaining -= hourCount * 60
            days = dayCount > 0 ? String(dayCount) : ""
            hours = String(hourCount)
            minutes = String(min(9999, remaining))
        }

        var duration: TimeInterval {
            let total = (Int(days) ?? 0) * 86400 + (Int(hours) ?? 0) * 3600 + (Int(minutes) ?? 0) * 60
            return TimeInterval(total)
        }
    }

    private static let icons: [IconOption] = [
        IconOption(symbol: "hourglass", label: "Hourglass"),
        IconOption(symbol: "briefcase.fill", label: "Work"),
        IconOption(symbol: "laptopcomputer", label: "Computer"),
        IconOption(symbol: "book.fill", label: "Study"),
        IconOption(symbol: "graduationcap.fill", label: "School"),
        IconOption(symbol: "pencil", label: "Writing"),
        IconOption(symbol: "phone.fill", label: "Call"),
        IconOption(symbol: "envelope.fill", label: "Email"),
        IconOption(symbol: "washer.fill", label: "Laundry"),
        IconOption(symbol: "fork.knife", label: "Meal"),
        IconOption(symbol: "frying.pan.fill", label: "Cooking"),
        IconOption(symbol: "cup.and.saucer.fill", label: "Coffee break"),
        IconOption(symbol: "cart.fill", label: "Shopping"),
        IconOption(symbol: "house.fill", label: "Home"),
        IconOption(symbol: "leaf.fill", label: "Plants"),
        IconOption(symbol: "pawprint.fill", label: "Pet"),
        IconOption(symbol: "airplane", label: "Travel"),
        IconOption(symbol: "car.fill", label: "Car"),
        IconOption(symbol: "heart.fill", label: "Health"),
        IconOption(symbol: "pills.fill", label: "Medicine"),
        IconOption(symbol: "dumbbell.fill", label: "Exercise"),
        IconOption(symbol: "bed.double.fill", label: "Sleep"),
        IconOption(symbol: "creditcard.fill", label: "Bills"),
        IconOption(symbol: "gift.fill", label: "Gift")
    ]

    private let timer: TaskTimer?
    private let initialParts: TimeParts
    private let onSave: (Draft) -> Void
    private let onCancel: () -> Void

    @State private var name: String
    @State private var icon: String
    @State private var color: TimerColor
    @State private var parts: TimeParts
    @State private var reminder: Int?
    @State private var mode: Mode
    @State private var date: Date
    @State private var showsAllIcons = false
    @FocusState private var nameIsFocused: Bool

    init(
        timer: TaskTimer?,
        mode: Mode = .deadline,
        onSave: @escaping (Draft) -> Void,
        onCancel: @escaping () -> Void
    ) {
        let initialParts = timer.map { TimeParts(duration: $0.duration) } ?? TimeParts(duration: 3600)
        self.timer = timer
        self.initialParts = initialParts
        self.onSave = onSave
        self.onCancel = onCancel
        _name = State(initialValue: timer?.name ?? "")
        _icon = State(initialValue: timer?.icon ?? "hourglass")
        _color = State(initialValue: timer?.color ?? .blue)
        _parts = State(initialValue: initialParts)
        _reminder = State(initialValue: timer?.reminderMinutes)
        _mode = State(initialValue: timer.map { $0.isDeadline ? .deadline : .timer } ?? mode)
        _date = State(initialValue: Self.startingDate(for: timer))
    }

    private static func startingDate(for timer: TaskTimer?) -> Date {
        let calendar = Calendar.current
        if let timer, timer.isDeadline { return timer.endDate }
        if let timer, timer.isRunning(at: Date()) {
            return calendar.dateInterval(of: .minute, for: timer.endDate)?.start ?? timer.endDate
        }
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        return calendar.date(bySettingHour: 18, minute: 0, second: 0, of: tomorrow) ?? tomorrow
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var duration: TimeInterval {
        if let timer, parts == initialParts { return timer.duration }
        return parts.duration
    }

    private var schedule: Schedule { mode == .deadline ? .deadline(date) : .timer(duration) }
    private var hasChangedSchedule: Bool { timer?.schedule != schedule }

    private var canSave: Bool {
        guard !trimmedName.isEmpty else { return false }
        if mode == .timer { return duration > 0 }
        return date > Date() || !hasChangedSchedule
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(timer == nil ? "New task" : "Edit task")
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                modeSwitch
            }
            nameField
            if mode == .deadline {
                deadlineFields
            } else {
                timerFields
            }
            reminderRow
            appearance
            footer
        }
        .padding(16)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { DispatchQueue.main.async { nameIsFocused = true } }
    }

    private var modeSwitch: some View {
        HStack(spacing: 2) {
            ForEach(Mode.allCases) { option in
                let isSelected = option == mode
                Button { mode = option } label: {
                    Label(option.rawValue, systemImage: option.symbol)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(isSelected ? Color.accentColor : .clear, in: ButtonShape.standard)
                        .contentShape(ButtonShape.standard)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    private var nameField: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(color.color.gradient, in: RoundedRectangle(cornerRadius: 9))
                .accessibilityHidden(true)
            TextField("What is due?", text: $name)
                .textFieldStyle(.plain)
                .font(.title3)
                .focused($nameIsFocused)
                .accessibilityLabel("Task name")
        }
        .padding(8)
        .card()
    }

    private var deadlineFields: some View {
        VStack(spacing: 12) {
            CalendarGrid(date: $date, tint: color.color)
            Divider()
            HStack(spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "clock").foregroundStyle(color.color)
                    Text("Time")
                }
                Spacer()
                ViewThatFits(in: .horizontal) {
                    timeChips([9, 12, 18])
                    timeChips([9, 18])
                    timeChips([18])
                }
                ClockField(date: $date, tint: color.color)
            }
        }
        .padding(12)
        .card()
    }

    private func timeChips(_ hours: [Int]) -> some View {
        HStack(spacing: 6) {
            ForEach(hours, id: \.self) { hour in
                Chip(title: Self.hourLabel(hour), isSelected: isAt(hour), tint: color.color) { setTime(hour) }
                    .fixedSize()
            }
        }
    }

    private static func hourLabel(_ hour: Int) -> String {
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date()) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    private func isAt(_ hour: Int) -> Bool {
        let time = Calendar.current.dateComponents([.hour, .minute], from: date)
        return time.hour == hour && time.minute == 0
    }

    private func setTime(_ hour: Int) {
        date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: date) ?? date
    }

    private var timerFields: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                numberTile("Days", text: $parts.days, maxDigits: 3)
                numberTile("Hours", text: $parts.hours, maxDigits: 4)
                numberTile("Minutes", text: $parts.minutes, maxDigits: 4, step: 5)
            }
            HStack(spacing: 6) {
                ForEach([(15, "15m"), (30, "30m"), (60, "1h"), (120, "2h"), (240, "4h"), (1440, "24h")], id: \.0) { minutes, title in
                    Chip(title: title, isSelected: parts.duration == Double(minutes * 60), tint: color.color, fills: true) {
                        parts = TimeParts(duration: Double(minutes * 60))
                    }
                }
            }
            if timer?.isDeadline == false {
                Text(hasChangedSchedule ? "Saving starts this timer again." : "The time left will not change.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .card()
    }

    private func numberTile(_ label: String, text: Binding<String>, maxDigits: Int, step: Int = 1) -> some View {
        VStack(spacing: 6) {
            Text(label).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            TextField(label, text: text, prompt: Text("0"))
                .textFieldStyle(.plain)
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .frame(height: 34)
                .accessibilityLabel(label)
                .onChange(of: text.wrappedValue) { _, value in
                    let cleaned = Self.sanitize(value, maxDigits: maxDigits)
                    if cleaned != value { text.wrappedValue = cleaned }
                }
            HStack(spacing: 14) {
                stepButton("minus", "Fewer \(label.lowercased())") {
                    text.wrappedValue = String(max(0, (Int(text.wrappedValue) ?? 0) - step))
                }
                stepButton("plus", "More \(label.lowercased())") {
                    text.wrappedValue = String(min(maxDigits == 3 ? 999 : 9999, (Int(text.wrappedValue) ?? 0) + step))
                }
            }
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }

    private func stepButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .frame(width: 22, height: 22)
                .background(Color.primary.opacity(0.1), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var reminderRow: some View {
        HStack {
            HStack(spacing: 6) {
                Image(systemName: "bell").foregroundStyle(color.color)
                Text("Remind me")
            }
            Spacer()
            Menu {
                reminderButton("Automatic", nil)
                Divider()
                ForEach([10, 15, 30, 60, 120, 240], id: \.self) { reminderButton(Self.reminderLabel($0), $0) }
                Divider()
                reminderButton("Never", 0)
            } label: {
                HStack(spacing: 5) {
                    Text(Self.reminderLabel(reminder)).fontWeight(.medium)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .fixedSize()
            .accessibilityLabel("Remind me")
        }
        .padding(12)
        .card()
    }

    private func reminderButton(_ title: String, _ value: Int?) -> some View {
        Toggle(title, isOn: Binding(get: { reminder == value }, set: { _ in reminder = value }))
    }

    private static func reminderLabel(_ minutes: Int?) -> String {
        guard let minutes else { return "Automatic" }
        if minutes == 0 { return "Never" }
        if minutes < 60 { return "Every \(minutes) minutes" }
        return minutes == 60 ? "Every hour" : "Every \(minutes / 60) hours"
    }

    private var visibleIcons: [IconOption] {
        if showsAllIcons { return Self.icons }
        let first = Array(Self.icons.prefix(7))
        guard !first.contains(where: { $0.symbol == icon }),
              let selected = Self.icons.first(where: { $0.symbol == icon }) else { return first }
        return first.dropLast() + [selected]
    }

    private var appearance: some View {
        VStack(spacing: 8) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 8), spacing: 4) {
                ForEach(visibleIcons) { option in
                    iconButton(option.symbol, option.label, isSelected: option.symbol == icon) { icon = option.symbol }
                }
                if !showsAllIcons {
                    iconButton("ellipsis", "More icons", isSelected: false) { showsAllIcons = true }
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 8)) {
                ForEach(TimerColor.allCases) { option in
                    let isSelected = option == color
                    Button { color = option } label: {
                        Circle()
                            .fill(option.color.gradient)
                            .frame(width: 22, height: 22)
                            .overlay {
                                if isSelected {
                                    Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(.white)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(option.label)
                    .accessibilityLabel(option.label)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .padding(10)
        .card()
    }

    private func iconButton(_ symbol: String, _ label: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(isSelected ? color.color : .primary)
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .background(isSelected ? color.color.opacity(0.2) : .clear, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var footer: some View {
        HStack(spacing: 8) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let left = mode == .deadline ? date.timeIntervalSince(context.date) : duration
                VStack(alignment: .leading, spacing: 0) {
                    Text(left > 0 ? TimeText.short(left) : mode == .deadline ? "Already passed" : "Set a time")
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                    if left > 0 {
                        let end = mode == .deadline ? date : context.date.addingTimeInterval(left)
                        Text("until \(end.formatted(.dateTime.weekday().day().month().hour().minute()))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .lineLimit(1)
                .fixedSize()
            }
            Spacer(minLength: 0)
            Button(action: onCancel) { Label("Cancel", systemImage: "xmark") }
                .keyboardShortcut(.cancelAction)
                .buttonStyle(ActionButton(kind: .standard))
            Button(action: save) { Label("Save", systemImage: "checkmark") }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(ActionButton(kind: .prominent))
                .disabled(!canSave)
        }
    }

    private static func sanitize(_ value: String, maxDigits: Int) -> String {
        let digits = value.filter { ("0"..."9").contains($0) }
        let significant = digits.drop { $0 == "0" }
        if significant.isEmpty {
            return digits.isEmpty ? "" : "0"
        }
        return String(significant.prefix(maxDigits))
    }

    private func save() {
        guard canSave else { return }
        onSave(Draft(name: trimmedName, icon: icon, color: color, schedule: schedule, reminderMinutes: reminder))
    }
}
