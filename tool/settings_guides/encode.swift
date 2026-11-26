import AppKit
import AVFoundation

let args = Array(CommandLine.arguments.dropFirst())
let url = URL(fileURLWithPath: args[0])
let temp = url.deletingLastPathComponent().appendingPathComponent(UUID().uuidString + ".mp4")
let writer = try AVAssetWriter(outputURL: temp, fileType: .mp4)
let w = 960, h = 540
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
  AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h,
  AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 420000]
])
let adapter = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
  kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
  kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h,
])
writer.add(input)
guard writer.startWriting() else { fatalError(writer.error.debugDescription) }
writer.startSession(atSourceTime: .zero)
var tick: Int64 = 0
precondition(args.count >= 3 && args.count % 2 == 1)
for index in stride(from: 1, to: args.count, by: 2) {
  let frames = Int(args[index])!
  precondition(frames > 0)
  let path = args[index + 1]
  let image = NSImage(contentsOfFile: path)!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
  var buffer: CVPixelBuffer?
  precondition(CVPixelBufferPoolCreatePixelBuffer(nil, adapter.pixelBufferPool!, &buffer) == kCVReturnSuccess)
  let b = buffer!
  CVPixelBufferLockBaseAddress(b, [])
  let ctx = CGContext(data: CVPixelBufferGetBaseAddress(b), width: w, height: h, bitsPerComponent: 8,
                      bytesPerRow: CVPixelBufferGetBytesPerRow(b), space: CGColorSpaceCreateDeviceRGB(),
                      bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue)!
  ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
  CVPixelBufferUnlockBaseAddress(b, [])
  for _ in 0..<frames {
    while !input.isReadyForMoreMediaData {
      guard writer.status == .writing else { fatalError(writer.error.debugDescription) }
      Thread.sleep(forTimeInterval: 0.01)
    }
    precondition(adapter.append(b, withPresentationTime: CMTime(value: tick, timescale: 10)))
    tick += 1
  }
}
writer.endSession(atSourceTime: CMTime(value: tick, timescale: 10))
input.markAsFinished()
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
guard writer.status == .completed else { fatalError(writer.error.debugDescription) }
if FileManager.default.fileExists(atPath: url.path) { _ = try FileManager.default.replaceItemAt(url, withItemAt: temp) }
else { try FileManager.default.moveItem(at: temp, to: url) }
