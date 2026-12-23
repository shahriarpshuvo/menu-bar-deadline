import ServiceManagement
import SwiftUI

@main
enum Launcher {
    static func main() {
        if CommandLine.arguments.contains(VoiceHelper.flag) {
            Task.detached { await VoiceHelper.run() }
            dispatchMain()
        }
        DeadlineApp.main()
    }
}

struct DeadlineApp: App {
    @State private var store: TimerStore

    init() {
        UserDefaults.standard.register(defaults: [Speaker.enabledKey: true, TimerStore.syncKey: true])
        let speaker = Speaker()
        speaker.prepare()
        let store = TimerStore(notifier: Notifier(speaker: speaker), cloud: CloudFolder())
        store.startTicking()
        _store = State(initialValue: store)
        if !UserDefaults.standard.bool(forKey: "didSetUpLogin") {
            try? SMAppService.mainApp.register()
            UserDefaults.standard.set(true, forKey: "didSetUpLogin")
        }
    }

    var body: some Scene {
        MenuBarExtra {
            ContentView(store: store)
        } label: {
            Image(nsImage: menuIcon)
            if !store.menuTitle.isEmpty {
                Text(store.menuTitle).monospacedDigit()
            }
        }
        .menuBarExtraStyle(.window)
    }

    private var menuIcon: NSImage {
        let active = store.active
        let size = NSImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        let symbol = NSImage(
            systemSymbolName: active?.icon ?? "hourglass",
            accessibilityDescription: active?.name ?? "Deadline"
        )
        guard let active else {
            return symbol?.withSymbolConfiguration(size) ?? NSImage()
        }
        let tinted = size.applying(.init(paletteColors: [NSColor(active.color.color)]))
        let image = symbol?.withSymbolConfiguration(tinted) ?? NSImage()
        image.isTemplate = false
        return image
    }
}
