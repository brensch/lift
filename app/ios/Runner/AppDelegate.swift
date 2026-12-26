import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        // iOS starts this app off screen for what the watch sends, before (or without) any
        // Flutter: it is taken, and kept, from here on.
        _ = WatchBridgeManager.shared
        return super.application(application, didFinishLaunchingWithOptions: options)
    }

    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
        WatchBridgePlugin.register(with: engineBridge.pluginRegistry.registrar(forPlugin: "WatchBridgePlugin")!)
        LiveStatusPlugin.register(with: engineBridge.pluginRegistry.registrar(forPlugin: "LiveStatusPlugin")!)
        AppIconPlugin.register(with: engineBridge.pluginRegistry.registrar(forPlugin: "AppIconPlugin")!)
        HealthWorkoutPlugin.register(with: engineBridge.pluginRegistry.registrar(forPlugin: "HealthWorkoutPlugin")!)
        SharedFilePlugin.register(with: engineBridge.pluginRegistry.registrar(forPlugin: "SharedFilePlugin")!)
        PushPlugin.register(with: engineBridge.pluginRegistry.registrar(forPlugin: "PushPlugin")!)
        ImagesPlugin.register(with: engineBridge.pluginRegistry.registrar(forPlugin: "ImagesPlugin")!)
        VideoWriterPlugin.register(with: engineBridge.pluginRegistry.registrar(forPlugin: "VideoWriterPlugin")!)
        ScreenOnPlugin.register(with: engineBridge.pluginRegistry.registrar(forPlugin: "ScreenOnPlugin")!)
        TapFeelPlugin.register(with: engineBridge.pluginRegistry.registrar(forPlugin: "TapFeelPlugin")!)
    }
}
