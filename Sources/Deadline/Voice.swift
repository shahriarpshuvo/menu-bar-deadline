import AppKit
import AVFoundation
import FluidAudio

enum VoiceHelper {
    static let flag = "--speak"
    static let models = URL.applicationSupportDirectory.appending(path: "Deadline/Voice")
    static let ready = models.appending(path: "ready")

    static func run() async {
        do {
            let arguments = CommandLine.arguments
            guard let index = arguments.firstIndex(of: flag), arguments.count > index + 2 else { exit(2) }
            try FileManager.default.createDirectory(at: models, withIntermediateDirectories: true)
            let manager = KokoroAneManager(directory: models)
            try await manager.initialize()
            try await manager.synthesize(text: arguments[index + 1], voice: "af_heart", speed: 0.95)
                .write(to: URL(fileURLWithPath: arguments[index + 2]), options: .atomic)
            try Data().write(to: ready)
            exit(0)
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            exit(1)
        }
    }
}

@MainActor
final class Speaker {
    static let enabledKey = "voiceEnabled"

    private let system = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private var queue: Task<Void, Never>?

    private var isEnabled: Bool { UserDefaults.standard.bool(forKey: Self.enabledKey) }
    private var hasKokoro: Bool { FileManager.default.fileExists(atPath: VoiceHelper.ready.path) }

    func prepare() {
        guard isEnabled, !hasKokoro else { return }
        Task {
            if let file = await Self.synthesize("Ready.", timeout: 1800) {
                try? FileManager.default.removeItem(at: file)
            }
        }
    }

    func say(_ text: String, after sound: NSSound?) {
        let previous = queue
        queue = Task {
            await previous?.value
            sound?.play()
            guard isEnabled else { return }
            let file = hasKokoro ? await Self.synthesize(text, timeout: 30) : nil
            guard let file else {
                system.speak(AVSpeechUtterance(string: text))
                return
            }
            defer { try? FileManager.default.removeItem(at: file) }
            guard let player = try? AVAudioPlayer(contentsOf: file) else { return }
            self.player = player
            player.play()
            try? await Task.sleep(for: .seconds(player.duration + 0.3))
        }
    }

    private nonisolated static func synthesize(_ text: String, timeout: TimeInterval) async -> URL? {
        let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).wav")
        let process = Process()
        process.executableURL = Bundle.main.executableURL
        process.arguments = [VoiceHelper.flag, text, file.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let succeeded = await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
            process.terminationHandler = { done.resume(returning: $0.terminationStatus == 0) }
            do {
                try process.run()
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                    if process.isRunning { process.terminate() }
                }
            } catch {
                process.terminationHandler = nil
                done.resume(returning: false)
            }
        }
        return succeeded ? file : nil
    }
}
