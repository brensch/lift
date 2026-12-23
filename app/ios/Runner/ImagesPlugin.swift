import Flutter
import Photos
import UIKit

/// A picture or video the app made (a share card), into the phone's photos,
/// or a picture onto its pasteboard: the "schlift/images" channel Dart calls
/// (`lib/services/image_saver.dart`), the same one Android answers
/// (`images/Images.kt`). The PNG goes as it is, so what's see-through
/// stays see-through.
public class ImagesPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "schlift/images",
            binaryMessenger: registrar.messenger()
        )
        registrar.addMethodCallDelegate(ImagesPlugin(), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let path = (call.arguments as? [String: Any])?["path"] as? String else {
            result(FlutterError(code: "invalid_args", message: "Missing path", details: nil))
            return
        }
        let url = URL(fileURLWithPath: path)
        switch call.method {
        case "saveToPhotos":
            saveToPhotos(url, result: result)
        case "copyImage":
            guard let data = try? Data(contentsOf: url) else {
                result(false)
                return
            }
            UIPasteboard.general.setData(data, forPasteboardType: "public.png")
            result(true)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// Asks once to add to the photos (only to add: nothing is read), then
    /// adds it. False when refused.
    private func saveToPhotos(_ url: URL, result: @escaping FlutterResult) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { result(false) }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(
                    with: url.pathExtension == "mp4" ? .video : .photo,
                    fileURL: url,
                    options: nil
                )
            } completionHandler: { done, error in
                if let error = error {
                    NSLog("Images: not saved: \(error.localizedDescription)")
                }
                DispatchQueue.main.async { result(done) }
            }
        }
    }
}
