import SwiftUI

struct EditorView: View {
    private enum Field: Hashable {
        case name, days, hours, minutes
    }

    enum Mode: String, CaseIterable, Identifiable {
        case deadline = "Deadline"
        case timer = "Timer"
        var id: String { rawValue }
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
    @FocusState private var focusedField: Field?

    init(
        timer: TaskTimer?,
        mode: Mode = .deadline,
        onSave: @escaping (Draft) -> Void,
        onCancel: @escaping () -> Void
    ) {
        let initialParts = timer.map { TimeParts(duration: $0.duration) } ?? TimeParts()
        self.timer = timer
        self.initialParts = initialParts
        self.onSave = onSave
        self.onCancel = onCancel
        _name = State(initialValue: timer?.name ?? "")
        _icon = State(initialValue: timer?.icon ?? "hourglass")
        _color = State(initialValue: timer?.color ?? .blue)
        _parts = State(initialValue: initialParts)
        _mode = State(initialValue: timer.map { $0.isDeadline ? .deadline : .timer } ?? mode)
        _date = State(initialValue: Self.startingDate(for: timer))
        _reminder = State(initialValue: timer?.reminderMinutes)
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var duration: TimeInterval {
        if let timer, parts == initialParts {
            return timer.duration
        }
        return parts.duration
    }

    private static func startingDate(for timer: TaskTimer?) -> Date {
        let calendar = Calendar.current
        if let timer, timer.isDeadline { return timer.endDate }
        if let timer, timer.isRunning(at: Date()) {
            return calendar.dateInterval(of: .minute, for: timer.endDate)?.start ?? timer.endDate
        }
        let tomorrow = Date().addingTimeInterval(86400)
        return calendar.dateInterval(of: .hour, for: tomorrow)?.start ?? tomorrow
    }

    private var hasChangedSchedule: Bool { timer?.schedule != schedule }

    private var schedule: Schedule {
        mode == .deadline ? .deadline(date) : .timer(duration)
    }

    private var canSave: Bool {
        guard !trimmedName.isEmpty else { return false }
        if mode == .timer { return duration > 0 }
        return date > Date() || !hasChangedSchedule
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("\(timer == nil ? "New" : "Edit") \(mode.rawValue.lowercased())")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            TextField("Task name", text: $name)
                .textFieldStyle(.roundedBorder)
                .focused($focusedField, equals: .name)
                .accessibilityLabel("Task name")

            if timer != nil {
                Picker("Type", selection: $mode) {
                    ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            if mode == .deadline {
                deadlineFields
            } else {
                timerFields
            }

            Picker("Remind me", selection: $reminder) {
                Text(automaticLabel).tag(Int?.none)
                Divider()
                ForEach([10, 15, 30, 60, 120, 240], id: \.self) { minutes in
                    Text(Self.reminderLabel(minutes)).tag(Int?.some(minutes))
                }
                Divider()
                Text("Never").tag(Int?.some(0))
            }

            iconGrid
            colorRow

            HStack {
                Spacer()
                Button("Cancel", action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button("Save", action: save)
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSave)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            DispatchQueue.main.async {
                focusedField = .name
            }
        }
    }

    private var deadlineFields: some View {
        HStack(alignment: .top, spacing: 16) {
            DatePicker("Date", selection: $date, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel("Deadline date")
            VStack(alignment: .leading, spacing: 6) {
                Text("Time").font(.caption).foregroundStyle(.secondary)
                DatePicker("Time", selection: $date, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.stepperField)
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel("Deadline time")
                Text("Time left").font(.caption).foregroundStyle(.secondary).padding(.top, 8)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let left = date.timeIntervalSince(context.date)
                    Text(left > 0 ? TimeText.short(left) : "Already passed")
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(left > 0 ? color.color : .red)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var timerFields: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                numberField("Days", text: $parts.days, maxDigits: 3, field: .days)
                numberField("Hours", text: $parts.hours, maxDigits: 4, field: .hours)
                numberField("Minutes", text: $parts.minutes, maxDigits: 4, field: .minutes)
            }
            if timer?.isDeadline == false {
                Text(hasChangedSchedule ? "Saving starts this timer again." : "The time left will not change.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var automaticLabel: String {
        "Automatic, more often near the end"
    }

    private static func reminderLabel(_ minutes: Int) -> String {
        if minutes < 60 { return "Every \(minutes) minutes" }
        return minutes == 60 ? "Every hour" : "Every \(minutes / 60) hours"
    }

    private var iconGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 8), spacing: 4) {
            ForEach(Self.icons) { option in
                let isSelected = option.symbol == icon
                Button {
                    icon = option.symbol
                } label: {
                    Image(systemName: option.symbol)
                        .font(.system(size: 14))
                        .foregroundStyle(isSelected ? color.color : Color.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background(
                            isSelected ? color.color.opacity(0.2) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 7)
                        )
                        .overlay {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 7)
                                    .strokeBorder(color.color, lineWidth: 1.5)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(option.label)
                .accessibilityLabel(option.label)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Icon")
    }

    private var colorRow: some View {
        HStack(spacing: 4) {
            ForEach(TimerColor.allCases) { option in
                let isSelected = option == color
                Button {
                    color = option
                } label: {
                    Circle()
                        .fill(option.color)
                        .frame(width: 18, height: 18)
                        .padding(4)
                        .overlay {
                            if isSelected {
                                Circle().strokeBorder(Color.primary, lineWidth: 2)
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
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Color")
    }

    private func numberField(_ label: String, text: Binding<String>, maxDigits: Int, field: Field) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(label, text: text, prompt: Text("0"))
                .textFieldStyle(.roundedBorder)
                .monospacedDigit()
                .focused($focusedField, equals: field)
                .accessibilityLabel(label)
                .onChange(of: text.wrappedValue) { _, newValue in
                    let cleaned = Self.sanitize(newValue, maxDigits: maxDigits)
                    if cleaned != newValue {
                        text.wrappedValue = cleaned
                    }
                }
        }
        .frame(maxWidth: .infinity)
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
