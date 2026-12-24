import AVFoundation
import PhotosUI
import SwiftUI
import Vision
import VisionKit

struct QRScanner: View {
    let onScan: (AuthenticatorSetup) -> Void

    @Environment(\.openURL) private var openURL
    @State private var access = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var unavailable = false
    @State private var picking: PhotosPickerItem?
    @State private var errorMessage: String?
    @State private var isReading = false

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Color(red: 0.055, green: 0.09, blue: 0.16)
                if access == .authorized && DataScannerViewController.isSupported
                    && DataScannerViewController.isAvailable && !unavailable
                {
                    if errorMessage == nil && picking == nil {
                        CameraView(onCode: receive, failed: { unavailable = true })
                    }
                } else if access == .notDetermined && DataScannerViewController.isSupported {
                    ProgressView().tint(.white)
                } else {
                    unavailableCamera
                }
                if isReading { ProgressView().tint(.white) }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 370)
            .clipShape(.rect(cornerRadius: 24))
            .overlay { viewfinder.allowsHitTesting(false) }
            PhotosPicker(selection: $picking, matching: .images) {
                Label("Choose from Photos", systemImage: "photo.on.rectangle")
            }
            .buttonStyle(BlueButtonStyle())
            .disabled(isReading)
        }
        .task {
            guard DataScannerViewController.isSupported, access == .notDetermined else { return }
            _ = await AVCaptureDevice.requestAccess(for: .video)
            access = AVCaptureDevice.authorizationStatus(for: .video)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            access = AVCaptureDevice.authorizationStatus(for: .video)
            unavailable = false
        }
        .task(id: picking) {
            guard let picking else { return }
            isReading = true
            defer {
                isReading = false
                self.picking = nil
            }
            do {
                guard let data = try await picking.loadTransferable(type: Data.self), !data.isEmpty else {
                    throw SetupError.unreadableImage
                }
                let setup = try await Self.readImage(data)
                if !Task.isCancelled { onScan(setup) }
            } catch is CancellationError {
                return
            } catch {
                if !Task.isCancelled { errorMessage = (error as? SetupError ?? .unreadableImage).localizedDescription }
            }
        }
        .sensoryFeedback(.error, trigger: errorMessage) { _, message in message != nil }
        .notice($errorMessage, title: "Unable to scan")
    }

    private var viewfinder: some View {
        Canvas { context, size in
            let area = CGRect(origin: .zero, size: size).insetBy(dx: 20, dy: 20)
            let arm = max(0, min(36, area.width * 0.15))
            var path = Path()
            for x in [area.minX, area.maxX] {
                for y in [area.minY, area.maxY] {
                    let dx: CGFloat = x == area.minX ? 1 : -1
                    let dy: CGFloat = y == area.minY ? 1 : -1
                    path.move(to: CGPoint(x: x + dx * arm, y: y))
                    path.addArc(
                        tangent1End: CGPoint(x: x, y: y),
                        tangent2End: CGPoint(x: x, y: y + dy * arm), radius: arm * 0.4)
                    path.addLine(to: CGPoint(x: x, y: y + dy * arm))
                }
            }
            context.stroke(path, with: .color(.white.opacity(0.88)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
    }

    private var unavailableCamera: some View {
        VStack(spacing: 12) {
            Image(systemName: "camera.fill").font(.title)
            Text("Camera unavailable").font(.headline)
            if access == .denied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(.plain)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(.white.opacity(0.15), in: .rect(cornerRadius: 10))
            }
        }
        .foregroundStyle(.white)
        .padding()
        .multilineTextAlignment(.center)
    }

    private func receive(_ text: String) {
        guard errorMessage == nil, !isReading else { return }
        do {
            onScan(try AuthenticatorSetup.scan(text))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private nonisolated static func readImage(_ data: Data) async throws -> AuthenticatorSetup {
        let scan = VNDetectBarcodesRequest()
        scan.symbologies = [.qr]
        try VNImageRequestHandler(data: data).perform([scan])
        guard let results = scan.results else { throw SetupError.unreadableImage }
        let values = results.compactMap(\.payloadStringValue)
        guard let code = values.first(where: { $0.lowercased().hasPrefix("otpauth") }) else {
            throw SetupError.invalidQR
        }
        return try AuthenticatorSetup.scan(code)
    }
}

private struct CameraView: UIViewControllerRepresentable {
    let onCode: (String) -> Void
    let failed: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(view: self)
    }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let camera = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced,
            recognizesMultipleItems: false,
            isHighlightingEnabled: true
        )
        camera.delegate = context.coordinator
        do {
            try camera.startScanning()
        } catch {
            Task { @MainActor in failed() }
        }
        return camera
    }

    func updateUIViewController(_ camera: DataScannerViewController, context: Context) {
        context.coordinator.view = self
    }

    static func dismantleUIViewController(_ camera: DataScannerViewController, coordinator: Coordinator) {
        camera.delegate = nil
        camera.stopScanning()
    }

    @MainActor final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var view: CameraView

        init(view: CameraView) {
            self.view = view
        }

        func dataScanner(
            _ scanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]
        ) {
            for case .barcode(let barcode) in addedItems {
                if let text = barcode.payloadStringValue {
                    scanner.stopScanning()
                    view.onCode(text)
                    break
                }
            }
        }

        func dataScanner(
            _ scanner: DataScannerViewController,
            becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable
        ) {
            view.failed()
        }
    }
}
