import Flutter
import UIKit
import UserNotifications

/// This iPhone's token from Apple's push service (APNs), for the server to
/// send it notifications: the "schlift/push" channel Dart calls
/// (`lib/services/push_service.dart`), the same one Android answers
/// (`push/Push.kt`). Asked only once notifications are allowed; the token
/// comes back through the app delegate, which hands it to every plugin
/// registered as one.
public class PushPlugin: NSObject, FlutterPlugin {
    /// Who asked for the token, waiting for Apple to answer.
    private var waiting: [FlutterResult] = []

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "schlift/push",
            binaryMessenger: registrar.messenger()
        )
        let plugin = PushPlugin()
        registrar.addMethodCallDelegate(plugin, channel: channel)
        registrar.addApplicationDelegate(plugin)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "token":
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                let allowed = [.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus)
                DispatchQueue.main.async {
                    guard allowed else {
                        result(nil)
                        return
                    }
                    self.waiting.append(result)
                    UIApplication.shared.registerForRemoteNotifications()
                }
            }
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func answer(_ value: Any?) {
        let callers = waiting
        waiting = []
        for caller in callers {
            caller(value)
        }
    }

    public func application(
        _: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        answer(deviceToken.map { String(format: "%02x", $0) }.joined())
    }

    public func application(
        _: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        NSLog("Push: no token: \(error.localizedDescription)")
        answer(FlutterError(code: "push", message: error.localizedDescription, details: nil))
    }
}
