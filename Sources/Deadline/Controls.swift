import SwiftUI

extension View {
    func card() -> some View {
        background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    }
}

enum ButtonShape {
    static let standard = RoundedRectangle(cornerRadius: 7)
}

struct ActionButton: ButtonStyle {
    enum Kind {
        case prominent, standard, quiet
    }

    let kind: Kind

    func makeBody(configuration: Configuration) -> some View {
        Content(kind: kind, configuration: configuration)
    }

    private struct Content: View {
        let kind: Kind
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .labelStyle(.titleAndIcon)
                .fontWeight(.medium)
                .foregroundStyle(kind == .prominent ? Color.white : Color.primary)
                .padding(.horizontal, kind == .quiet ? 8 : 12)
                .frame(height: 28)
                .background(background, in: ButtonShape.standard)
                .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
                .contentShape(ButtonShape.standard)
                .onHover { isHovered = $0 }
                .animation(.easeOut(duration: 0.12), value: isHovered)
        }

        private var background: Color {
            switch kind {
            case .prominent: .accentColor.opacity(isHovered ? 0.88 : 1)
            case .standard: .primary.opacity(isHovered ? 0.15 : 0.1)
            case .quiet: .primary.opacity(isHovered ? 0.08 : 0)
            }
        }
    }
}

struct ProgressBar: View {
    let value: Double
    let tint: Color

    var body: some View {
        GeometryReader { space in
            Capsule().fill(Color.primary.opacity(0.12))
                .overlay(alignment: .leading) {
                    Capsule().fill(tint).frame(width: max(5, space.size.width * value))
                }
        }
        .frame(height: 5)
        .accessibilityElement()
        .accessibilityLabel("Time elapsed")
        .accessibilityValue(value.formatted(.percent.precision(.fractionLength(0))))
    }
}

struct Chip: View {
    let title: String
    let isSelected: Bool
    let tint: Color
    var fills = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.callout.weight(.medium))
                .monospacedDigit()
                .lineLimit(1)
                .padding(.horizontal, 8)
                .frame(maxWidth: fills ? .infinity : nil)
                .frame(height: 26)
                .background(isSelected ? tint.opacity(0.28) : Color.primary.opacity(0.08), in: ButtonShape.standard)
                .contentShape(ButtonShape.standard)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct ClockField: View {
    @Binding var date: Date
    let tint: Color
    @State private var hour = ""
    @State private var minute = ""
    @FocusState private var isFocused: Bool

    private let calendar = Calendar.current
    private let usesTwelveHours = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current)?.contains("a") ?? false

    var body: some View {
        HStack(spacing: 6) {
            HStack(spacing: 1) {
                field("Hour", $hour)
                Text(":").fontWeight(.semibold).fixedSize()
                field("Minute", $minute)
            }
            .padding(.horizontal, 4)
            .frame(height: 30)
            .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(isFocused ? tint : .clear, lineWidth: 1.5) }
            if usesTwelveHours {
                Chip(title: isAfternoon ? "PM" : "AM", isSelected: false, tint: tint) {
                    set(hour: (currentHour + 12) % 24, minute: currentMinute)
                }
            }
        }
        .onAppear(perform: show)
        .onChange(of: date) { if !isFocused { show() } }
        .onChange(of: isFocused) { if !isFocused { show() } }
    }

    private func field(_ label: String, _ text: Binding<String>) -> some View {
        TextField(label, text: text)
            .textFieldStyle(.plain)
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .multilineTextAlignment(.center)
            .frame(width: 24)
            .focused($isFocused)
            .accessibilityLabel(label)
            .onChange(of: text.wrappedValue) { _, value in
                let digits = String(value.filter { ("0"..."9").contains($0) }.prefix(2))
                if digits != value { text.wrappedValue = digits }
                if isFocused { apply() }
            }
    }

    private var currentHour: Int { calendar.component(.hour, from: date) }
    private var currentMinute: Int { calendar.component(.minute, from: date) }
    private var isAfternoon: Bool { currentHour >= 12 }

    private func show() {
        let shown = usesTwelveHours ? (currentHour + 11) % 12 + 1 : currentHour
        hour = usesTwelveHours ? String(shown) : String(format: "%02d", shown)
        minute = String(format: "%02d", currentMinute)
    }

    private func apply() {
        guard var newHour = Int(hour), let newMinute = Int(minute), newMinute < 60 else { return }
        if usesTwelveHours {
            guard (1...12).contains(newHour) else { return }
            newHour = newHour % 12 + (isAfternoon ? 12 : 0)
        }
        guard newHour < 24 else { return }
        set(hour: newHour, minute: newMinute)
    }

    private func set(hour: Int, minute: Int) {
        date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date) ?? date
    }
}

struct CalendarGrid: View {
    @Binding var date: Date
    let tint: Color
    @State private var month: Date

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    init(date: Binding<Date>, tint: Color) {
        _date = date
        self.tint = tint
        _month = State(initialValue: date.wrappedValue)
    }

    private var days: [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let count = calendar.range(of: .day, in: .month, for: month)?.count else { return [] }
        let offset = (calendar.component(.weekday, from: interval.start) - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: offset)
            + (0..<count).map { calendar.date(byAdding: .day, value: $0, to: interval.start) }
    }

    private var weekdays: [String] {
        let names = calendar.shortStandaloneWeekdaySymbols
        return (0..<7).map { names[($0 + calendar.firstWeekday - 1) % 7] }
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "calendar").foregroundStyle(tint)
                Text(month.formatted(.dateTime.month(.abbreviated).year())).font(.headline).lineLimit(1).fixedSize()
                Spacer()
                shortcut("Today", 0)
                shortcut("Tomorrow", 1)
                arrow("chevron.left", "Previous month", -1)
                arrow("chevron.right", "Next month", 1)
            }
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(weekdays, id: \.self) {
                    Text($0).font(.caption.weight(.medium)).foregroundStyle(.secondary).frame(height: 20)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day { cell(day) } else { Color.clear.frame(height: 30) }
                }
            }
        }
        .onChange(of: date) { _, new in month = new }
    }

    private func cell(_ day: Date) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: date)
        let isToday = calendar.isDateInToday(day)
        let isPast = day < calendar.startOfDay(for: Date())
        return Button { choose(day) } label: {
            Text(day.formatted(.dateTime.day()))
                .fontWeight(isSelected || isToday ? .bold : .regular)
                .monospacedDigit()
                .foregroundStyle(isSelected ? Color.white : isToday ? tint : Color.primary)
                .frame(width: 30, height: 30)
                .background(isSelected ? AnyShapeStyle(tint.gradient) : AnyShapeStyle(.clear), in: Circle())
                .overlay { if isToday, !isSelected { Circle().strokeBorder(tint, lineWidth: 1.5) } }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isPast)
        .opacity(isPast ? 0.35 : 1)
        .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func shortcut(_ title: String, _ offset: Int) -> some View {
        let day = calendar.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        return Chip(title: title, isSelected: calendar.isDate(day, inSameDayAs: date), tint: tint) { choose(day) }
    }

    private func arrow(_ symbol: String, _ label: String, _ offset: Int) -> some View {
        Button { month = calendar.date(byAdding: .month, value: offset, to: month) ?? month } label: {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func choose(_ day: Date) {
        let time = calendar.dateComponents([.hour, .minute], from: date)
        date = calendar.date(bySettingHour: time.hour ?? 18, minute: time.minute ?? 0, second: 0, of: day) ?? day
    }
}
