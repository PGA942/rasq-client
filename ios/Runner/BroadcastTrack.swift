import CoreImage
import CryptoKit
import Flutter
import Network
import WebRTC
import flutter_webrtc

/// A screen track on the existing Flutter WebRTC peer connection. Only the current
/// broadcast extension has the per-run frame key, delivered through the shared keychain.
final class BroadcastTrack {
  private let queue = DispatchQueue(label: "rasq.broadcast.receive")
  private let imageContext = CIContext(options: [.cacheIntermediates: false])
  private let listener: NWListener
  private let secret = SymmetricKey(size: .bits256)
  private let source: RTCVideoSource
  private let capturer: RTCVideoCapturer
  private let run: String
  private var connections: [ObjectIdentifier: NWConnection] = [:]
  private var sender: NWConnection?
  private var stopped = false
  private var firstFrame: ((Bool) -> Void)?
  private let lost: () -> Void

  init?(run: String, streamId: String, lost: @escaping () -> Void) {
    guard let plugin = FlutterWebRTCPlugin.sharedSingleton(), let factory = plugin.peerConnectionFactory,
          let stream = plugin.stream(forId: streamId, peerConnectionId: nil) else { return nil }
    let params = NWParameters.tcp
    params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
    guard let listener = try? NWListener(using: params) else { return nil }
    self.listener = listener
    self.run = run
    self.lost = lost
    source = factory.videoSource(forScreenCast: true)
    capturer = RTCVideoCapturer(delegate: source)
    stream.addVideoTrack(factory.videoTrack(with: source, trackId: UUID().uuidString))
  }

  func start(_ ready: @escaping (Bool) -> Void) {
    firstFrame = ready
    listener.stateUpdateHandler = { [weak self] state in
      guard let self, !self.stopped else { return }
      switch state {
      case .ready:
        let bytes = self.secret.withUnsafeBytes { Data($0) }
        guard let port = self.listener.port?.rawValue,
              BroadcastCommand(id: self.run, mode: "live", port: port, key: bytes).store() else { self.end(); return }
      case .failed: self.end()
      default: break
      }
    }
    listener.newConnectionHandler = { [weak self] conn in
      guard let self, !self.stopped, self.sender == nil, self.connections.count < 4 else { conn.cancel(); return }
      self.connections[ObjectIdentifier(conn)] = conn
      conn.start(queue: self.queue)
      self.readHeader(conn)
      self.queue.asyncAfter(deadline: .now() + 5) { [weak self, weak conn] in
        if let self, let conn, self.sender !== conn { self.drop(conn) }
      }
    }
    listener.start(queue: queue)
    queue.asyncAfter(deadline: .now() + 15) { [weak self] in
      if let self, self.firstFrame != nil { self.end() }
    }
  }

  private func readHeader(_ conn: NWConnection) {
    conn.receive(minimumIncompleteLength: 4, maximumLength: 4) { [weak self] data, _, _, _ in
      guard let self, !self.stopped else { return }
      guard let data, data.count == 4 else { self.drop(conn); return }
      let count = data.reduce(0) { $0 * 256 + Int($1) }
      guard count > 28, count <= BroadcastCommand.frameLimit else { self.drop(conn); return }
      conn.receive(minimumIncompleteLength: count, maximumLength: count) { [weak self] body, _, _, _ in
        guard let self, !self.stopped else { return }
        guard let body, body.count == count, let box = try? AES.GCM.SealedBox(combined: body),
              let jpeg = try? AES.GCM.open(box, using: self.secret),
              self.sender == nil || self.sender === conn, self.draw(jpeg) else { self.drop(conn); return }
        self.sender = conn
        if let callback = self.firstFrame {
          self.firstFrame = nil
          DispatchQueue.main.async { callback(true) }
        }
        self.readHeader(conn)
      }
    }
  }

  private func draw(_ jpeg: Data) -> Bool {
    guard let image = CIImage(data: jpeg) else { return false }
    let width = Int(image.extent.width), height = Int(image.extent.height)
    guard (1...960).contains(width), (1...960).contains(height) else { return false }
    var buffer: CVPixelBuffer?
    let options = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
    guard CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, options, &buffer) == kCVReturnSuccess,
          let buffer else { return false }
    imageContext.render(image, to: buffer)
    let frame = RTCVideoFrame(buffer: RTCCVPixelBuffer(pixelBuffer: buffer), rotation: ._0,
                              timeStampNs: Int64(DispatchTime.now().uptimeNanoseconds))
    source.capturer(capturer, didCapture: frame)
    return true
  }

  private func drop(_ conn: NWConnection) {
    connections.removeValue(forKey: ObjectIdentifier(conn))
    conn.cancel()
    if sender === conn { end() }
  }

  private func end() {
    guard !stopped else { return }
    stopped = true
    listener.cancel()
    for conn in connections.values { conn.cancel() }
    connections.removeAll()
    if let callback = firstFrame {
      firstFrame = nil
      DispatchQueue.main.async { callback(false) }
    } else { DispatchQueue.main.async(execute: lost) }
  }

  func close() { queue.async { self.end() } }
}
