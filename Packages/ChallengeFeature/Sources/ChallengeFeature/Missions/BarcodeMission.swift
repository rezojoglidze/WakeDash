import Foundation
import Observation
import QuartzCore
import WakeDashCore

/// Finds the registered code, or any code, with the camera.
@MainActor
@Observable
final class BarcodeMission {
    enum Status: Equatable {
        case starting
        case scanning
        case matched
        case denied
        /// No camera, or another app is using it.
        case unavailable
    }

    /// `nil` when any code will do.
    let target: Barcode?
    private(set) var status = Status.starting
    private(set) var preview: CALayer?
    private(set) var hasTorch = false
    /// Incremented whenever a different code is seen.
    private(set) var wrongTick = 0
    var isTorchOn = false {
        didSet { scanner.setTorch(isTorchOn) }
    }

    @ObservationIgnored private let scanner: any BarcodeScanning
    @ObservationIgnored private var lastWrong: String?

    init(target: Barcode?, scanner: any BarcodeScanning) {
        self.target = target
        self.scanner = scanner
    }

    /// Runs until the code is found, the camera stops or the task is cancelled.
    /// Returns whether the code was found.
    func run() async -> Bool {
        if status == .matched { return true }
        status = .starting
        var permission = scanner.permission
        if permission == .notDetermined { permission = await scanner.requestPermission() }
        guard permission == .authorized else {
            status = .denied
            return false
        }
        do {
            let codes = try await scanner.start()
            guard !Task.isCancelled else {
                scanner.stop()
                return false
            }
            preview = scanner.previewLayer
            hasTorch = scanner.hasTorch
            status = .scanning
            for await code in codes {
                if target == nil || code == target?.payload {
                    status = .matched
                    stop()
                    return true
                }
                // The camera reports the same code many times a second.
                if code != lastWrong {
                    lastWrong = code
                    wrongTick += 1
                }
            }
        } catch {
            status = .unavailable
        }
        stop()
        return false
    }

    func stop() {
        scanner.stop()
        preview = nil
        hasTorch = false
    }
}
