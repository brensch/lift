import Flutter
import UIKit

/// A CSV another app shared to Schlift (a Hevy or Strong export): Info.plist's
/// CFBundleDocumentTypes puts Schlift in the share sheet for one, iOS opens the
/// app with the file's URL (SceneDelegate), and this keeps its text until Dart
/// takes it on the "schlift/shared_file" channel (`SharedFileService`), the
/// same one Android answers (`share/SharedFile.kt`).
public class SharedFilePlugin: NSObject, FlutterPlugin {
    /// Bigger than any training history; a file past it isn't one.
    private static let maxBytes = 32 * 1024 * 1024

    private static var shared: SharedFilePlugin?
    private static var pending: String?

    private var channel: FlutterMethodChannel?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "schlift/shared_file",
            binaryMessenger: registrar.messenger()
        )
        let plugin = SharedFilePlugin()
        plugin.channel = channel
        registrar.addMethodCallDelegate(plugin, channel: channel)
        shared = plugin
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "take":
            result(SharedFilePlugin.pending)
            SharedFilePlugin.pending = nil
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// Keeps the file at `url` for Dart and tells it, when it is a file that
    /// reads as text.
    static func receive(_ url: URL) {
        guard url.isFileURL else { return }
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped {
                url.stopAccessingSecurityScopedResource()
            }
        }
        guard let data = try? Data(contentsOf: url),
              data.count <= maxBytes,
              let text = String(data: data, encoding: .utf8)
        else { return }
        pending = text
        shared?.channel?.invokeMethod("shared", arguments: nil)
    }
}
