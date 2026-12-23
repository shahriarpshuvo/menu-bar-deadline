import SwiftUI

struct ContentView: View {
    enum Screen: Equatable {
        case list, settings, new(EditorView.Mode), edit(TaskTimer)
    }

    let store: TimerStore
    @State private var screen = Screen.list

    private let rowHeight: CGFloat = 72

    var body: some View {
        Group {
            switch screen {
            case .list:
                list
            case .settings:
                SettingsView(store: store) { screen = .list }
            case .new(let mode):
                EditorView(timer: nil, mode: mode) { draft in
                    store.add(draft)
                    screen = .list
                } onCancel: { screen = .list }
            case .edit(let timer):
                EditorView(timer: timer) { draft in
                    store.update(timer.id, draft)
                    screen = .list
                } onCancel: { screen = .list }
            }
        }
        .frame(width: 380)
        .fixedSize(horizontal: false, vertical: true)
        .background(WindowFitter())
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var list: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(nsImage: NSImage(named: "Logo") ?? NSApplication.shared.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 36, height: 36)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Deadline").font(.headline)
                    Text(store.summary).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                AddButton { screen = .new($0) }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            Divider()
            if store.timers.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "hourglass").font(.largeTitle).foregroundStyle(.secondary)
                    Text("No tasks yet").font(.headline)
                    Text("Add a deadline or a timer to see how long is left.").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(store.sorted) { timer in
                            TimerRow(
                                timer: timer, now: store.now, isActive: store.active?.id == timer.id,
                                onActivate: { store.activate(timer.id) },
                                onPause: { store.pause(timer.id) },
                                onEdit: { screen = .edit(timer) },
                                onRestart: { store.restart(timer.id) },
                                onDelete: { store.delete(timer.id) }
                            )
                            .frame(height: rowHeight)
                        }
                    }
                    .padding(8)
                }
                .frame(height: min(CGFloat(store.timers.count), 5) * (rowHeight + 4) + 12)
            }
            if let message = store.saveError ?? store.syncError {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
            }
            Divider()
            HStack {
                Button { screen = .settings } label: { Label("Settings", systemImage: "gearshape") }
                    .keyboardShortcut(",")
                Spacer()
                Button { NSApplication.shared.terminate(nil) } label: { Label("Quit", systemImage: "power") }
                    .keyboardShortcut("q")
            }
            .buttonStyle(ActionButton(kind: .quiet))
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
        }
    }
}

struct AddButton: View {
    let onAdd: (EditorView.Mode) -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button { onAdd(.deadline) } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus").font(.system(size: 11, weight: .bold))
                    Text("Add").fontWeight(.semibold)
                }
                .padding(.leading, 13)
                .padding(.trailing, 10)
                .frame(height: 30)
                .contentShape(Rectangle())
            }
            .keyboardShortcut("n")
            .help("Add a deadline")
            .accessibilityLabel("Add deadline")
            Rectangle().fill(Color.primary.opacity(0.18)).frame(width: 1, height: 16)
            Menu {
                Button("New deadline", systemImage: "calendar") { onAdd(.deadline) }
                Button("New timer", systemImage: "timer") { onAdd(.timer) }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .frame(width: 28, height: 30)
                    .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .accessibilityLabel("Choose deadline or timer")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .background(Color.primary.opacity(0.08), in: ButtonShape.standard)
        .overlay { ButtonShape.standard.strokeBorder(Color.primary.opacity(0.1)) }
        .fixedSize()
    }
}

struct WindowFitter: NSViewRepresentable {
    final class FitView: NSView {
        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            fit()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            fit()
        }

        private func fit() {
            DispatchQueue.main.async { [weak self] in
                guard let self, let window, bounds.height > 0 else { return }
                var frame = window.frame
                guard abs(frame.height - bounds.height) > 0.5 else { return }
                frame.origin.y = frame.maxY - bounds.height
                frame.size.height = bounds.height
                window.setFrame(frame, display: true)
            }
        }
    }

    func makeNSView(context: Context) -> FitView { FitView() }
    func updateNSView(_ nsView: FitView, context: Context) {}
}

struct TimerRow: View {
    let timer: TaskTimer
    let now: Date
    let isActive: Bool
    let onActivate: () -> Void
    let onPause: () -> Void
    let onEdit: () -> Void
    let onRestart: () -> Void
    let onDelete: () -> Void

    private var tint: Color { timer.color.color }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: timer.icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(tint.gradient, in: RoundedRectangle(cornerRadius: 10))
                .opacity(timer.isPaused ? 0.5 : 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(timer.name).fontWeight(.semibold).lineLimit(1).help(timer.name)
                HStack(spacing: 6) {
                    Text(status).font(.callout).monospacedDigit().fixedSize()
                    Spacer(minLength: 0)
                    if timer.isDeadline {
                        Text(timer.endDate, format: .dateTime.day().month().hour().minute())
                            .font(.caption)
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(.secondary)
                ProgressBar(value: timer.progress(at: now), tint: tint)
            }
            mainButton
            Menu {
                if timer.isRunning(at: now), !isActive {
                    Button("Show in menu bar", systemImage: "menubar.rectangle", action: onActivate)
                }
                Button("Edit", systemImage: "pencil", action: onEdit)
                if !timer.isDeadline {
                    Button("Restart", systemImage: "arrow.counterclockwise", action: onRestart)
                }
                Divider()
                Button("Delete", systemImage: "trash", role: .destructive, action: onDelete)
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Actions for \(timer.name)")
        }
        .padding(.horizontal, 10)
        .frame(maxHeight: .infinity)
        .background(isActive ? tint.opacity(0.16) : Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())
        .onTapGesture { if timer.isRunning(at: now) { onActivate() } }
    }

    private var status: String {
        if timer.isDone(at: now) { return "Done" }
        let left = TimeText.full(timer.remaining(at: now))
        if timer.isPaused { return timer.isDeadline ? "Quiet, \(left)" : "Paused, \(left)" }
        return "\(left) left"
    }

    private var mainButton: some View {
        let (symbol, label, action): (String, String, () -> Void) =
            if timer.isDone(at: now), timer.isDeadline {
                ("calendar", "Set a new deadline for", onEdit)
            } else if timer.isDone(at: now) {
                ("arrow.counterclockwise", "Restart", onRestart)
            } else if timer.isPaused {
                ("play.fill", "Start", onActivate)
            } else {
                ("pause.fill", "Pause", onPause)
            }
        return Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(tint.opacity(0.18), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel("\(label) \(timer.name)")
    }
}
