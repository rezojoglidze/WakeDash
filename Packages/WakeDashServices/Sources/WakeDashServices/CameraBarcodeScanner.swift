import AVFoundation
import OSLog
import WakeDashCore

/// Reads barcodes and QR codes with the back camera. Nothing is recorded or stored.
@MainActor
public final class CameraBarcodeScanner: NSObject, BarcodeScanning {
    enum Failure: Error {
        case noCamera
        case cannotReadCodes
    }

    nonisolated static let types: [AVMetadataObject.ObjectType] = [
        .ean13, .ean8, .upce, .code128, .code39, .code93, .itf14, .interleaved2of5, .codabar,
        .qr, .dataMatrix, .aztec, .pdf417,
    ]

    public private(set) var previewLayer: CALayer?
    private var capture: Capture?
    private var continuation: AsyncStream<String>.Continuation?
    private let logger = Logger.wakedash("Camera")

    public override init() { super.init() }

    public var permission: CameraPermission {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: .authorized
        case .notDetermined: .notDetermined
        case .denied, .restricted: .denied
        @unknown default: .denied
        }
    }

    public func requestPermission() async -> CameraPermission {
        _ = await AVCaptureDevice.requestAccess(for: .video)
        return permission
    }

    public var hasTorch: Bool { capture?.device.hasTorch ?? false }

    public func setTorch(_ isOn: Bool) {
        guard let device = capture?.device, device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = isOn ? .on : .off
            device.unlockForConfiguration()
        } catch {
            logger.error("Could not switch the light: \(error.localizedDescription)")
        }
    }

    public func start() async throws -> AsyncStream<String> {
        stop()
        guard let device = AVCaptureDevice.default(for: .video) else { throw Failure.noCamera }
        let capture = try Capture(device: device, delegate: self)
        let layer = AVCaptureVideoPreviewLayer(session: capture.session)
        layer.videoGravity = .resizeAspectFill
        self.capture = capture
        previewLayer = layer
        let (stream, continuation) = AsyncStream<String>.makeStream(bufferingPolicy: .bufferingNewest(1))
        self.continuation = continuation
        await capture.start()
        return stream
    }

    public func stop() {
        setTorch(false)
        continuation?.finish()
        continuation = nil
        previewLayer = nil
        guard let capture else { return }
        self.capture = nil
        Task { await capture.stop() }
    }
}

extension CameraBarcodeScanner: AVCaptureMetadataOutputObjectsDelegate {
    public nonisolated func metadataOutput(
        _ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection
    ) {
        let codes = metadataObjects.compactMap { ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }
        guard let code = codes.first(where: { !$0.isEmpty }) else { return }
        // The output is set up to call back on the main queue.
        MainActor.assumeIsolated { _ = continuation?.yield(code) }
    }
}

/// Starting and stopping a capture session blocks, so it happens off the main thread.
/// `AVCaptureSession` may be used from any thread as long as calls don't overlap, which the queue ensures.
private final class Capture: @unchecked Sendable {
    let session = AVCaptureSession()
    let device: AVCaptureDevice
    private let queue = DispatchQueue(label: "wakedash.camera")

    init(device: AVCaptureDevice, delegate: any AVCaptureMetadataOutputObjectsDelegate) throws {
        self.device = device
        let input = try AVCaptureDeviceInput(device: device)
        let output = AVCaptureMetadataOutput()
        guard session.canAddInput(input), session.canAddOutput(output) else {
            throw CameraBarcodeScanner.Failure.cannotReadCodes
        }
        session.addInput(input)
        session.addOutput(output)
        output.setMetadataObjectsDelegate(delegate, queue: .main)
        output.metadataObjectTypes = CameraBarcodeScanner.types.filter(output.availableMetadataObjectTypes.contains)
        if device.isAutoFocusRangeRestrictionSupported {
            try device.lockForConfiguration()
            device.autoFocusRangeRestriction = .near
            device.unlockForConfiguration()
        }
    }

    func start() async {
        await withCheckedContinuation { done in
            queue.async {
                self.session.startRunning()
                done.resume()
            }
        }
    }

    func stop() async {
        await withCheckedContinuation { done in
            queue.async {
                self.session.stopRunning()
                done.resume()
            }
        }
    }
}
