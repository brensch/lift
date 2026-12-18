import CoreHaptics
import Flutter
import UIKit

/// The "Tap feel" setting: Schlift's own feels, the same on every phone, and
/// the iPhone's haptics, each by the name Dart knows it by
/// (`lib/logic/tap_felt.dart`), on the "schlift/tap_feel" channel Android
/// answers too (`feel/TapFeel.kt`).
public class TapFeelPlugin: NSObject, FlutterPlugin {
    /// The feels an iPhone has, in the order the page lists them, each
    /// with how it plays.
    static let feels: [(name: String, play: () -> Bool)] = [
        ("double_knock", DoubleKnock.play),
        ("light", impact(.light)),
        ("medium", impact(.medium)),
        ("heavy", impact(.heavy)),
        ("soft", impact(.soft)),
        ("rigid", impact(.rigid)),
        ("selection", { UISelectionFeedbackGenerator().selectionChanged(); return true }),
        ("success", notification(.success)),
        ("warning", notification(.warning)),
        ("error", notification(.error)),
    ]

    private static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) -> () -> Bool {
        { UIImpactFeedbackGenerator(style: style).impactOccurred(); return true }
    }

    private static func notification(_ kind: UINotificationFeedbackGenerator.FeedbackType) -> () -> Bool {
        { UINotificationFeedbackGenerator().notificationOccurred(kind); return true }
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "schlift/tap_feel",
            binaryMessenger: registrar.messenger()
        )
        registrar.addMethodCallDelegate(TapFeelPlugin(), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "available":
            result(Self.feels.map(\.name))
        case "play":
            let name = (call.arguments as? [String: Any])?["feel"] as? String ?? ""
            // False when it isn't one of [feels].
            result(Self.feels.first { $0.name == name }?.play() ?? false)
        default:
            result(FlutterMethodNotImplemented)
        }
    }
}

/// Two full, crisp taps 100 ms apart, as Android's reject (a double click):
/// Core Haptics, on an iPhone that has it (an 8 or later).
private enum DoubleKnock {
    private static var engine: CHHapticEngine?

    static func play() -> Bool {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return false }
        do {
            let engine = try running()
            let knock = { (offset: TimeInterval) in
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.6),
                    ],
                    relativeTime: offset
                )
            }
            let pattern = try CHHapticPattern(events: [knock(0), knock(0.1)], parameters: [])
            try engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
            return true
        } catch {
            NSLog("TapFeel: double knock not played: \(error.localizedDescription)")
            return false
        }
    }

    /// The engine, started; made again if the system stopped it.
    private static func running() throws -> CHHapticEngine {
        if let engine {
            return engine
        }
        let made = try CHHapticEngine()
        made.isAutoShutdownEnabled = true
        made.stoppedHandler = { _ in engine = nil }
        made.resetHandler = { engine = nil }
        try made.start()
        engine = made
        return made
    }
}
