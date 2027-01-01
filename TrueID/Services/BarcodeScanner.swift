import AVFoundation
import SwiftUI
import UIKit

struct BarcodeScanner: UIViewControllerRepresentable {
    let torch: Bool
    let onScan: (String) -> Void
    let onError: (String) -> Void

    func makeUIViewController(context: Context) -> ScannerController {
        ScannerController(onScan: onScan, onError: onError)
    }

    func updateUIViewController(_ controller: ScannerController, context: Context) {
        controller.setTorch(torch)
    }

    static func dismantleUIViewController(_ controller: ScannerController, coordinator: ()) {
        controller.stop()
    }
}

final class ScannerController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "TrueID.capture")
    private let onScan: (String) -> Void
    private let onError: (String) -> Void
    private var camera: AVCaptureDevice?
    private var preview: AVCaptureVideoPreviewLayer?
    private var configured = false
    private var delivered = false
    private var wanted = false
    private var desiredTorch = false

    init(onScan: @escaping (String) -> Void, onError: @escaping (String) -> Void) {
        self.onScan = onScan
        self.onError = onError
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { return nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        view.layer.addSublayer(layer)
        preview = layer
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview?.frame = view.bounds
        if let connection = preview?.connection, connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        queue.async { self.wanted = true }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: start()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                if granted { self?.start() }
                else { self?.fail("Camera permission was denied. Enable camera access in Settings.") }
            }
        default: fail("Camera access is unavailable. Enable permission in Settings.")
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stop()
    }

    private func start() {
        queue.async {
            guard self.wanted, !self.delivered else { return }
            if !self.configured {
                guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                      let input = try? AVCaptureDeviceInput(device: device) else {
                    self.fail("A rear camera is required.")
                    return
                }
                let output = AVCaptureMetadataOutput()
                self.session.beginConfiguration()
                if self.session.canSetSessionPreset(.high) { self.session.sessionPreset = .high }
                guard self.session.canAddInput(input) else {
                    self.session.commitConfiguration()
                    self.fail("The camera could not be configured.")
                    return
                }
                self.session.addInput(input)
                guard self.session.canAddOutput(output) else {
                    self.session.removeInput(input)
                    self.session.commitConfiguration()
                    self.fail("The camera output could not be configured.")
                    return
                }
                self.session.addOutput(output)
                output.setMetadataObjectsDelegate(self, queue: self.queue)
                guard output.availableMetadataObjectTypes.contains(.pdf417) else {
                    self.session.commitConfiguration()
                    self.fail("PDF417 scanning is unavailable on this device.")
                    return
                }
                output.metadataObjectTypes = [.pdf417]
                self.camera = device
                self.configured = true
                self.session.commitConfiguration()
            }
            if !self.session.isRunning { self.session.startRunning() }
            self.applyTorch(self.desiredTorch)
        }
    }

    func setTorch(_ enabled: Bool) {
        queue.async {
            self.desiredTorch = enabled
            if self.wanted && self.session.isRunning && !self.delivered {
                self.applyTorch(enabled)
            }
        }
    }

    private func applyTorch(_ enabled: Bool) {
        guard let camera, camera.hasTorch,
              camera.isTorchModeSupported(enabled ? .on : .off) else { return }
        do {
            try camera.lockForConfiguration()
            defer { camera.unlockForConfiguration() }
            camera.torchMode = enabled ? .on : .off
        } catch {
            return
        }
    }

    func stop() {
        queue.async {
            self.wanted = false
            self.applyTorch(false)
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    private func fail(_ message: String) {
        DispatchQueue.main.async { self.onError(message) }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard wanted, !delivered,
              let code = metadataObjects.compactMap({ $0 as? AVMetadataMachineReadableCodeObject }).first(where: { $0.type == .pdf417 }),
              let value = code.stringValue, !value.isEmpty else { return }
        delivered = true
        applyTorch(false)
        if session.isRunning { session.stopRunning() }
        DispatchQueue.main.async { self.onScan(value) }
    }
}
