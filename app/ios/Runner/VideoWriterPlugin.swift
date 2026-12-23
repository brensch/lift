import AVFoundation
import Flutter

/// A square, silent H.264 video written a picture at a time: the
/// "schlift/video" channel Dart calls (`lib/services/video_writer.dart`), the
/// same one Android answers (`video/VideoWriter.kt`). Every call is made on
/// the one background queue.
public class VideoWriterPlugin: NSObject, FlutterPlugin {
    private var video: VideoFile?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let messenger = registrar.messenger()
        let channel = FlutterMethodChannel(
            name: "schlift/video",
            binaryMessenger: messenger,
            codec: FlutterStandardMethodCodec.sharedInstance(),
            taskQueue: messenger.makeBackgroundTaskQueue?()
        )
        registrar.addMethodCallDelegate(VideoWriterPlugin(), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        do {
            switch call.method {
            case "open":
                video?.cancel()
                video = nil
                guard let args = call.arguments as? [String: Any],
                      let path = args["path"] as? String,
                      let side = args["side"] as? Int,
                      let fps = args["fps"] as? Int
                else { throw VideoError.badCall }
                video = try VideoFile(url: URL(fileURLWithPath: path), side: side, fps: fps)
                result(nil)
            case "add":
                guard let video = video, let pixels = call.arguments as? FlutterStandardTypedData else {
                    throw VideoError.badCall
                }
                try video.add(pixels.data)
                result(nil)
            case "finish":
                guard let video = video else { throw VideoError.badCall }
                self.video = nil
                video.finish { error in result(error.map(Self.failed)) }
            case "cancel":
                video?.cancel()
                video = nil
                result(nil)
            default:
                result(FlutterMethodNotImplemented)
            }
        } catch {
            result(Self.failed(error))
        }
    }

    private static func failed(_ error: Error) -> FlutterError {
        FlutterError(code: "video_failed", message: error.localizedDescription, details: nil)
    }
}

private enum VideoError: Error {
    case badCall
    case notWritten
}

private final class VideoFile {
    private let url: URL
    private let side: Int
    private let fps: Int32
    private let writer: AVAssetWriter
    private let input: AVAssetWriterInput
    private let pictures: AVAssetWriterInputPixelBufferAdaptor
    private var frames: Int64 = 0

    init(url: URL, side: Int, fps: Int) throws {
        self.url = url
        self.side = side
        self.fps = Int32(fps)
        // It won't write over a file.
        try? FileManager.default.removeItem(at: url)
        writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: side,
            AVVideoHeightKey: side,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 12_000_000],
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
            ],
        ])
        input.expectsMediaDataInRealTime = false
        pictures = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
                kCVPixelBufferWidthKey as String: side,
                kCVPixelBufferHeightKey as String: side,
            ]
        )
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? VideoError.notWritten }
        writer.startSession(atSourceTime: .zero)
    }

    /// The next picture, in NV12: how bright each pixel is, a byte each, then
    /// the blue and red of each two by two.
    func add(_ pixels: Data) throws {
        guard pixels.count == side * side * 3 / 2 else { throw VideoError.badCall }
        while !input.isReadyForMoreMediaData {
            guard writer.status == .writing else { throw writer.error ?? VideoError.notWritten }
            Thread.sleep(forTimeInterval: 0.002)
        }
        guard let pool = pictures.pixelBufferPool else { throw writer.error ?? VideoError.notWritten }
        var made: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
        guard let picture = made else { throw VideoError.notWritten }
        fill(picture, with: pixels)
        guard pictures.append(picture, withPresentationTime: CMTime(value: frames, timescale: fps)) else {
            throw writer.error ?? VideoError.notWritten
        }
        frames += 1
    }

    func finish(_ done: @escaping (Error?) -> Void) {
        input.markAsFinished()
        // The last picture is up as long as the others.
        writer.endSession(atSourceTime: CMTime(value: frames, timescale: fps))
        writer.finishWriting { [writer] in
            done(writer.status == .completed ? nil : writer.error ?? VideoError.notWritten)
        }
    }

    func cancel() {
        writer.cancelWriting()
        try? FileManager.default.removeItem(at: url)
    }

    /// [pixels] in the encoder's own buffer, whose rows may be longer.
    private func fill(_ picture: CVPixelBuffer, with pixels: Data) {
        for (key, value) in [
            (kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2),
            (kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_ITU_R_709_2),
            (kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2),
        ] {
            CVBufferSetAttachment(picture, key, value, .shouldPropagate)
        }
        CVPixelBufferLockBaseAddress(picture, [])
        defer { CVPixelBufferUnlockBaseAddress(picture, []) }
        pixels.withUnsafeBytes { source in
            guard var from = source.baseAddress else { return }
            for (plane, rows) in [side, side / 2].enumerated() {
                guard let base = CVPixelBufferGetBaseAddressOfPlane(picture, plane) else { return }
                let across = CVPixelBufferGetBytesPerRowOfPlane(picture, plane)
                for row in 0 ..< rows {
                    memcpy(base + row * across, from, side)
                    from += side
                }
            }
        }
    }
}
