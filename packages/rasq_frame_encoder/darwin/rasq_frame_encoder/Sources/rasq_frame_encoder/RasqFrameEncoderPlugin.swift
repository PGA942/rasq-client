import AVFoundation
import Accelerate
import CoreVideo
#if os(iOS)
import Flutter
#else
import FlutterMacOS
#endif

/// D-918: RGBA のフレームを AVAssetWriter(H.264、VideoToolbox のハードウェアエンコード)で mp4 に。
public class RasqFrameEncoderPlugin: NSObject, FlutterPlugin {
  private var encoders: [Int: FrameWriter] = [:]
  private var nextId = 1
  private let queue = DispatchQueue(label: "io.rasq.frame_encoder")

  public static func register(with registrar: FlutterPluginRegistrar) {
    #if os(iOS)
    let messenger = registrar.messenger()
    #else
    let messenger = registrar.messenger
    #endif
    let channel = FlutterMethodChannel(name: "io.rasq/frame_encoder", binaryMessenger: messenger)
    registrar.addMethodCallDelegate(RasqFrameEncoderPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    queue.async {
      do {
        let value = try self.run(call.method, args)
        DispatchQueue.main.async { result(value) }
      } catch let e as EncoderError {
        DispatchQueue.main.async { result(FlutterError(code: "encoder", message: e.message, details: nil)) }
      } catch {
        DispatchQueue.main.async { result(FlutterError(code: "encoder", message: "\(error)", details: nil)) }
      }
    }
  }

  private func run(_ method: String, _ args: [String: Any]) throws -> Any? {
    switch method {
    case "start":
      guard let path = args["path"] as? String, let w = args["width"] as? Int, let h = args["height"] as? Int,
            let fps = args["fps"] as? Double else { throw EncoderError("bad arguments") }
      let bitrate = args["bitrate"] as? Int ?? 12_000_000
      let writer = try FrameWriter(path: path, width: w, height: h, fps: fps, bitrate: bitrate)
      let id = nextId
      nextId += 1
      encoders[id] = writer
      return id
    case "frame":
      guard let id = args["id"] as? Int, let w = encoders[id], let data = args["rgba"] as? FlutterStandardTypedData,
            let index = args["index"] as? Int else { throw EncoderError("no encoder") }
      try w.append(rgba: data.data, index: index)
      return nil
    case "finish":
      guard let id = args["id"] as? Int, let w = encoders.removeValue(forKey: id) else { throw EncoderError("no encoder") }
      try w.finish()
      return nil
    case "cancel":
      if let id = args["id"] as? Int, let w = encoders.removeValue(forKey: id) { w.cancel() }
      return nil
    default:
      throw EncoderError("unknown method \(method)")
    }
  }
}

struct EncoderError: Error {
  let message: String
  init(_ m: String) { message = m }
}

final class FrameWriter {
  private let writer: AVAssetWriter
  private let input: AVAssetWriterInput
  private let adaptor: AVAssetWriterInputPixelBufferAdaptor
  private let width: Int
  private let height: Int
  private let timescale: CMTimeScale = 600_000
  private let frameTicks: Int64
  private let url: URL

  init(path: String, width: Int, height: Int, fps: Double, bitrate: Int) throws {
    url = URL(fileURLWithPath: path)
    try? FileManager.default.removeItem(at: url)
    writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
    self.width = width
    self.height = height
    frameTicks = Int64((Double(timescale) / max(fps, 1)).rounded())
    let settings: [String: Any] = [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: width,
      AVVideoHeightKey: height,
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: bitrate,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
        AVVideoAllowFrameReorderingKey: false,
      ],
    ]
    input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
    input.expectsMediaDataInRealTime = false
    adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
      kCVPixelBufferWidthKey as String: width,
      kCVPixelBufferHeightKey as String: height,
    ])
    guard writer.canAdd(input) else { throw EncoderError("cannot add input") }
    writer.add(input)
    guard writer.startWriting() else { throw EncoderError("start: \(writer.error?.localizedDescription ?? "?")") }
    writer.startSession(atSourceTime: .zero)
  }

  func append(rgba: Data, index: Int) throws {
    guard rgba.count == width * height * 4 else { throw EncoderError("size") }
    while !input.isReadyForMoreMediaData {
      if writer.status == .failed { throw EncoderError("writer: \(writer.error?.localizedDescription ?? "?")") }
      Thread.sleep(forTimeInterval: 0.002)
    }
    guard let pool = adaptor.pixelBufferPool else { throw EncoderError("no pool: \(writer.error?.localizedDescription ?? "?")") }
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pb)
    guard let buffer = pb else { throw EncoderError("no buffer") }
    CVPixelBufferLockBaseAddress(buffer, [])
    defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
    guard let base = CVPixelBufferGetBaseAddress(buffer) else { throw EncoderError("no base") }
    let dstRow = CVPixelBufferGetBytesPerRow(buffer)
    try rgba.withUnsafeBytes { (src: UnsafeRawBufferPointer) in
      var s = vImage_Buffer(data: UnsafeMutableRawPointer(mutating: src.baseAddress!), height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width * 4)
      var d = vImage_Buffer(data: base, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: dstRow)
      // RGBA → BGRA
      let map: [UInt8] = [2, 1, 0, 3]
      let err = vImagePermuteChannels_ARGB8888(&s, &d, map, vImage_Flags(kvImageNoFlags))
      if err != kvImageNoError { throw EncoderError("permute \(err)") }
    }
    let t = CMTime(value: Int64(index) * frameTicks, timescale: timescale)
    if !adaptor.append(buffer, withPresentationTime: t) {
      throw EncoderError("append: \(writer.error?.localizedDescription ?? "?")")
    }
  }

  func finish() throws {
    input.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    if writer.status != .completed { throw EncoderError("finish: \(writer.error?.localizedDescription ?? "?")") }
  }

  func cancel() {
    writer.cancelWriting()
    try? FileManager.default.removeItem(at: url)
  }
}
