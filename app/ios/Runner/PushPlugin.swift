import Flutter
import UIKit
import UserNotifications

/// This iPhone's token from Apple's push service (APNs), for the server to
/// send it notifications, and what becomes of those notifications: the
/// "schlift/push" channel Dart calls (`lib/services/push_service.dart`),
/// the same one Android answers (`push/Push.kt`).
///
/// Each notification carries the server's payload (`src/push`) under
/// "payload". Tapped, the payload is kept for Dart; arriving while the app
/// is open, it is shown unless the payload says the app shows its own; a
/// silent one takes away the notifications its `dismiss` names.
public class PushPlugin: NSObject, FlutterPlugin {
    /// Who asked for the token, waiting for Apple to answer.
    private var waiting: [FlutterResult] = []
    private var channel: FlutterMethodChannel?
    /// A tapped notification's payload, until Dart takes it.
    private var opened: String?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "schlift/push",
            binaryMessenger: registrar.messenger()
        )
        let plugin = PushPlugin()
        plugin.channel = channel
        registrar.addMethodCallDelegate(plugin, channel: channel)
        registrar.addApplicationDelegate(plugin)
        // Taps and notifications arriving while the app is open come to the
        // app delegate, which hands them to every plugin registered as one
        // (this, and the local notifications' plugin for its own).
        let center = UNUserNotificationCenter.current()
        if center.delegate == nil {
            center.delegate = UIApplication.shared.delegate as? UNUserNotificationCenterDelegate
        }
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
        case "takeOpened":
            result(opened)
            opened = nil
        case "dismiss":
            let group = (call.arguments as? [String: Any])?["group"] as? String ?? ""
            PushPlugin.dismiss([group]) { result(nil) }
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// The server's payload in a notification's data, as sent.
    private static func payload(_ userInfo: [AnyHashable: Any]) -> String? {
        userInfo["payload"] as? String
    }

    private static func decoded(_ payload: String?) -> [String: Any] {
        guard let data = payload?.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return [:]
        }
        return json
    }

    /// Take away the delivered notifications of `groups`.
    private static func dismiss(_ groups: [String], done: @escaping () -> Void) {
        let wanted = Set(groups.filter { !$0.isEmpty })
        guard !wanted.isEmpty else {
            done()
            return
        }
        let center = UNUserNotificationCenter.current()
        center.getDeliveredNotifications { delivered in
            let ids = delivered.filter { note in
                let content = note.request.content
                let group = decoded(payload(content.userInfo))["group"] as? String ?? ""
                return wanted.contains(content.threadIdentifier) || wanted.contains(group)
                    || wanted.contains(note.request.identifier)
            }.map(\.request.identifier)
            center.removeDeliveredNotifications(withIdentifiers: ids)
            DispatchQueue.main.async(execute: done)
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
        let offline = (error as NSError).domain == NSURLErrorDomain
        answer(FlutterError(code: offline ? "no_network" : "push", message: error.localizedDescription, details: nil))
    }

    /// A silent message: the notifications it names go.
    public func application(
        _: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) -> Bool {
        guard let raw = PushPlugin.payload(userInfo) else { return false }
        let groups = PushPlugin.decoded(raw)["dismiss"] as? [String] ?? []
        PushPlugin.dismiss(groups) { completionHandler(groups.isEmpty ? .noData : .newData) }
        return true
    }

    /// One of the server's arriving while the app is open: shown, unless
    /// the app shows it its own way. Others are left to their plugin.
    public func userNotificationCenter(
        _: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        guard let raw = PushPlugin.payload(notification.request.content.userInfo) else { return }
        let showInApp = PushPlugin.decoded(raw)["show_in_app"] as? Bool ?? true
        completionHandler(showInApp ? [.banner, .list, .sound] : [])
    }

    /// One of the server's tapped: Dart is told, and takes its payload.
    public func userNotificationCenter(
        _: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        guard let raw = PushPlugin.payload(response.notification.request.content.userInfo) else { return }
        opened = raw
        channel?.invokeMethod("opened", arguments: nil)
        completionHandler()
    }
}
