import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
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
