import Flutter
import UIKit

/// Keeps the screen from going to sleep while a paced set counts: the
/// "schlift/screen_on" channel Android answers too (`MainActivity.kt`).
public class ScreenOnPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "schlift/screen_on",
            binaryMessenger: registrar.messenger()
        )
        registrar.addMethodCallDelegate(ScreenOnPlugin(), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard call.method == "keep" else {
            result(FlutterMethodNotImplemented)
            return
        }
        let keepOn = (call.arguments as? [String: Any])?["on"] as? Bool ?? false
        UIApplication.shared.isIdleTimerDisabled = keepOn
        result(nil)
    }
}
