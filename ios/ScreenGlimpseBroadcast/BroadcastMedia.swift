import AVFoundation
import CoreImage
import CryptoKit
import Network
import Photos
import ReplayKit

/// ReplayKit marks the device orientation. A portrait buffer needs the inverse
/// quarter turn for display, as in flutter_webrtc's broadcast frame reader.
enum BroadcastImage {
  static func upright(_ pixels: CVPixelBuffer, sample: CMSampleBuffer) -> CIImage {
    let image = CIImage(cvPixelBuffer: pixels)
    guard let raw = CMGetAttachment(sample, key: RPVideoSampleOrientationKey as CFString, attachmentModeOut: nil) as? NSNumber,
          let orientation = CGImagePropertyOrientation(rawValue: raw.uint32Value) else { return image }
    switch orientation {
    case .left: return image.oriented(.right)
    case .right: return image.oriented(.left)
    default: return image.oriented(orientation)
    }
  }
}

/// 記録中は拡張機能の一時領域に MP4 を書く。停止時に「写真」へ登録し、その ID だけを本体へ返す。
final class BroadcastMovie {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
  private var writer: AVAssetWriter?
  private var video: AVAssetWriterInput?
  private var audio: AVAssetWriterInput?
  private var adaptor: AVAssetWriterInputPixelBufferAdaptor?
  private let context = CIContext(options: [.cacheIntermediates: false])
  private var canvas = CGRect.zero
  private var startTime: CMTime?
  private var failed = false

  func append(_ sample: CMSampleBuffer, type: RPSampleBufferType) {
    guard !failed, CMSampleBufferDataIsReady(sample) else { return }
    do {
      let image = type == .video ? CMSampleBufferGetImageBuffer(sample).map { BroadcastImage.upright($0, sample: sample) } : nil
      if writer == nil {
        guard let image else { return }
        let scale = min(1, 1280 / max(image.extent.width, image.extent.height))
        let width = max(2, Int(image.extent.width * scale) / 2 * 2)
        let height = max(2, Int(image.extent.height * scale) / 2 * 2)
        canvas = CGRect(x: 0, y: 0, width: width, height: height)
        let output = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let picture = AVAssetWriterInput(mediaType: .video, outputSettings: [
          AVVideoCodecKey: AVVideoCodecType.h264,
          AVVideoWidthKey: width, AVVideoHeightKey: height,
          AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 2_000_000]
        ])
        // Encode upright pixels, so Photos and previews agree even if a player
        // ignores track transforms. Later device rotations fit the same canvas.
        adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: picture, sourcePixelBufferAttributes: [
          kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
          kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
          kCVPixelBufferIOSurfacePropertiesKey as String: [:]
        ])
        picture.expectsMediaDataInRealTime = true
        let sound = AVAssetWriterInput(mediaType: .audio, outputSettings: [
          AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 96000
        ])
        sound.expectsMediaDataInRealTime = true
        guard output.canAdd(picture), output.canAdd(sound) else { failed = true; return }
        output.add(picture)
        output.add(sound)
        guard output.startWriting() else { failed = true; return }
        let pts = CMSampleBufferGetPresentationTimeStamp(sample)
        output.startSession(atSourceTime: pts)
        startTime = pts
        writer = output
        video = picture
        audio = sound
      }
      guard let startTime, CMSampleBufferGetPresentationTimeStamp(sample) >= startTime else { return }
      if let image, video?.isReadyForMoreMediaData == true, let adaptor, let pool = adaptor.pixelBufferPool {
        var target: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &target) == kCVReturnSuccess, let target else { return }
        let scale = min(canvas.width / image.extent.width, canvas.height / image.extent.height)
        let scaled = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let centered = scaled.transformed(by: CGAffineTransform(translationX: canvas.midX - scaled.extent.midX,
                                                                 y: canvas.midY - scaled.extent.midY))
        let frame = centered.composited(over: CIImage(color: .black).cropped(to: canvas))
        context.render(frame, to: target)
        if !adaptor.append(target, withPresentationTime: CMSampleBufferGetPresentationTimeStamp(sample)) { failed = true }
      } else if type == .audioApp, let audio, audio.isReadyForMoreMediaData, !audio.append(sample) { failed = true }
    } catch { failed = true }
  }

  func finish() -> String? {
    defer { try? FileManager.default.removeItem(at: url) }
    guard !failed, let writer, writer.status == .writing else { cancel(); return nil }
    video?.markAsFinished()
    audio?.markAsFinished()
    // ReplayKit can terminate the extension as soon as broadcastFinished returns.
    let ready = DispatchSemaphore(value: 0)
    writer.finishWriting { ready.signal() }
    guard ready.wait(timeout: .now() + 8) == .success, writer.status == .completed else { return nil }
    var assetID: String?
    do {
      try PHPhotoLibrary.shared().performChangesAndWait {
        let request = PHAssetCreationRequest.forAsset()
        request.addResource(with: .video, fileURL: self.url, options: nil)
        assetID = request.placeholderForCreatedAsset?.localIdentifier
      }
      return assetID
    } catch { return nil }
  }

  func cancel() {
    if writer?.status == .writing { writer?.cancelWriting() }
    try? FileManager.default.removeItem(at: url)
  }
}

/// Only one encrypted JPEG is in flight. Slow receivers drop frames instead of queuing display buffers.
final class BroadcastFrames {
  private let connection: NWConnection
  private let key: SymmetricKey
  private let slot = DispatchSemaphore(value: 1)
  private var last = Date.distantPast

  init?(command: BroadcastCommand, disconnected: @escaping () -> Void) {
    guard let port = command.port.flatMap(NWEndpoint.Port.init(rawValue:)), let secret = command.key, secret.count == 32 else { return nil }
    key = SymmetricKey(data: secret)
    connection = NWConnection(host: "127.0.0.1", port: port, using: .tcp)
    connection.start(queue: DispatchQueue(label: "rasq.broadcast.send"))
    // The receiver sends no payload. Its EOF also stops ReplayKit if the host exits.
    connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { _, _, complete, error in
      if complete || error != nil { disconnected() }
    }
  }

  func send(_ makeJPEG: () -> Data?) {
    let now = Date()
    guard now.timeIntervalSince(last) >= 1.0 / 12, slot.wait(timeout: .now()) == .success else { return }
    last = now
    guard let jpeg = makeJPEG(), let sealed = try? AES.GCM.seal(jpeg, using: key).combined,
          sealed.count <= BroadcastCommand.frameLimit else { slot.signal(); return }
    var count = UInt32(sealed.count).bigEndian
    var packet = Data(bytes: &count, count: 4)
    packet.append(sealed)
    connection.send(content: packet, completion: .contentProcessed { [slot] _ in slot.signal() })
  }

  func close() { connection.cancel() }
}
