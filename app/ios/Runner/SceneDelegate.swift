import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
    /// Opened with a file (a CSV shared to Schlift): it goes to
    /// SharedFilePlugin; links go on to Flutter as before.
    override func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        super.scene(scene, willConnectTo: session, options: connectionOptions)
        connectionOptions.urlContexts.forEach { SharedFilePlugin.receive($0.url) }
    }

    override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        super.scene(scene, openURLContexts: URLContexts)
        URLContexts.forEach { SharedFilePlugin.receive($0.url) }
    }
}
