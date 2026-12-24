import AVFoundation
import Combine
import CoreImage
import Metal
import UIKit

/// UI entry points and published properties belong to the main queue. All
/// mutable AVFoundation state, including both sample streams, has one owner.
final class CameraEngine: NSObject, ObservableObject {
    @Published fileprivate(set) var ready = false
    @Published fileprivate(set) var isRecording = false
    @Published fileprivate(set) var isBusy = false
    @Published fileprivate(set) var isFront = false
    @Published fileprivate(set) var hasFlash = false
    @Published fileprivate(set) var zooms: [CGFloat] = [1]
    @Published fileprivate(set) var zoom: CGFloat = 1
    @Published fileprivate(set) var frame: CGImage?
    @Published var errorMessage: String?
    var onCapture: ((Result<URL, Error>, Bool) -> Void)?

    fileprivate var previewID = UUID()
    private let camera = CaptureBackend()

    override init() {
        super.init()
        camera.owner = self
    }

    deinit {
        camera.enqueue { $0.shutDown() }
    }

    func start(effect: Effect, orientation: UIInterfaceOrientation) {
        camera.enqueue { $0.start(effect: effect, orientation: orientation) }
    }

    func setOrientation(_ orientation: UIInterfaceOrientation) {
        camera.enqueue { $0.setOrientation(orientation) }
    }

    func stop() {
        camera.enqueue { $0.stop() }
    }

    func setEffect(_ effect: Effect) {
        camera.enqueue { $0.effect = effect }
    }

    func flip() {
        camera.enqueue { $0.flip() }
    }

    func setZoom(_ factor: CGFloat) {
        camera.enqueue { $0.setZoom(factor) }
    }

    func setFlash(_ enabled: Bool) {
        camera.enqueue { $0.setFlash(enabled) }
    }

    func takePhoto() {
        camera.enqueue { $0.takePhoto() }
    }

    func startRecording() {
        camera.enqueue { $0.startRecording() }
    }

    func stopRecording() {
        camera.enqueue { $0.finishRecording() }
    }
}

enum CameraFailure: LocalizedError {
    case unavailable
    case photo
    case movie

    var errorDescription: String? {
        switch self {
        case .unavailable: return "The camera is unavailable. Please try again."
        case .photo: return "The photo could not be saved. Please try again."
        case .movie: return "The video could not be saved. Please try again."
        }
    }
}

private final class CaptureBackend: NSObject {
    private enum Capture {
        case idle
        case photo(Int64)
        case recording(CameraMovieWriter)
        case finishing
    }

    weak var owner: CameraEngine?
    var effect: Effect = .night

    private let queue = DispatchQueue(label: "DuskScope.capture", qos: .userInitiated)
    private let session = AVCaptureSession()
    private let video = AVCaptureVideoDataOutput()
    private let audio = AVCaptureAudioDataOutput()
    private let photos = AVCapturePhotoOutput()
    private var camera: AVCaptureDeviceInput?
    private var microphone: AVCaptureDeviceInput?
    private var active = false
    private var orientation = UIInterfaceOrientation.portrait
    private var zoomBase: CGFloat = 1
    private var flash = false
    private var capture = Capture.idle
    private var photoData: Result<Data, Error>?
    private var videoSize: (width: Int, height: Int)?

    private let renderer = DispatchQueue(label: "DuskScope.preview", qos: .userInitiated)
    private let previewSlot = DispatchSemaphore(value: 1)
    private var previewID = UUID()
    private lazy var context: CIContext = {
        let options: [CIContextOption: Any] = [.cacheIntermediates: false, .useSoftwareRenderer: false]
        if let gpu = MTLCreateSystemDefaultDevice() {
            return CIContext(mtlDevice: gpu, options: options)
        }
        return CIContext(options: options)
    }()

    override init() {
        super.init()
        let center = NotificationCenter.default
        center.addObserver(
            self, selector: #selector(interrupted),
            name: AVCaptureSession.wasInterruptedNotification, object: session)
        center.addObserver(
            self, selector: #selector(resume),
            name: AVCaptureSession.interruptionEndedNotification, object: session)
        center.addObserver(
            self, selector: #selector(runtimeError(_:)),
            name: AVCaptureSession.runtimeErrorNotification, object: session)
    }

    func enqueue(_ action: @escaping (CaptureBackend) -> Void) {
        queue.async { action(self) }
    }

    private func publish(_ update: @escaping (CameraEngine) -> Void) {
        DispatchQueue.main.async { [weak owner] in
            if let owner { update(owner) }
        }
    }

    private func report(_ error: Error) {
        publish { $0.errorMessage = error.localizedDescription }
    }

    func start(effect: Effect, orientation: UIInterfaceOrientation) {
        self.effect = effect
        setOrientation(orientation)
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
            stop()
            return
        }
        active = true
        do {
            if camera == nil {
                try configureCamera(position: .back)
            }
            guard !session.isInterrupted else { return }
            if !session.isRunning {
                session.startRunning()
                if !session.isRunning && !session.isInterrupted {
                    throw CameraFailure.unavailable
                }
            }
        } catch {
            stop()
            report(error)
        }
    }

    func stop() {
        active = false
        invalidatePreview()
        finishRecording()
        if session.isRunning || session.isInterrupted { session.stopRunning() }
    }

    func shutDown() {
        stop()
        video.setSampleBufferDelegate(nil, queue: nil)
        audio.setSampleBufferDelegate(nil, queue: nil)
    }

    @objc private func interrupted() {
        enqueue { backend in
            guard backend.active else { return }
            backend.invalidatePreview()
            backend.finishRecording()
        }
    }

    @objc private func resume() {
        enqueue { backend in
            guard backend.active else { return }
            backend.start(effect: backend.effect, orientation: backend.orientation)
        }
    }

    @objc private func runtimeError(_ notification: Notification) {
        let error = notification.userInfo?[AVCaptureSessionErrorKey] as? AVError
        enqueue { backend in
            guard backend.active else { return }
            backend.invalidatePreview()
            backend.finishRecording(error: error)
            if error?.code == .mediaServicesWereReset {
                backend.start(effect: backend.effect, orientation: backend.orientation)
            } else {
                backend.stop()
                backend.report(error ?? CameraFailure.unavailable)
            }
        }
    }

    private func invalidatePreview() {
        videoSize = nil
        previewID = UUID()
        publish { [previewID] engine in
            engine.previewID = previewID
            engine.ready = false
            engine.frame = nil
        }
    }
}

// MARK: - Devices and connections

private extension CaptureBackend {
    func configureCamera(position: AVCaptureDevice.Position) throws {
        let types: [AVCaptureDevice.DeviceType] =
            position == .back
            ? [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera]
            : [.builtInWideAngleCamera, .builtInTrueDepthCamera]
        let device = types.lazy.compactMap {
            AVCaptureDevice.default($0, for: .video, position: position)
        }.first
        guard let device else { throw CameraFailure.unavailable }
        let input = try AVCaptureDeviceInput(device: device)
        try replaceCamera(with: input)
        camera = input
        invalidatePreview()
        configureConnection(video.connection(with: .video))
        configureZoom(for: device)
        let supportsFlash = device.hasFlash && photos.supportedFlashModes.contains(.on)
        publish { engine in
            engine.isFront = position == .front
            engine.hasFlash = supportsFlash
        }
    }

    // Query active-format zoom limits and flash support only after committing.
    func replaceCamera(with input: AVCaptureDeviceInput) throws {
        let previous = camera
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        if let previous { session.removeInput(previous) }
        guard session.canAddInput(input) else {
            if let previous, session.canAddInput(previous) { session.addInput(previous) }
            throw CameraFailure.unavailable
        }
        session.addInput(input)
        if session.canSetSessionPreset(.hd1920x1080) {
            session.sessionPreset = .hd1920x1080
        } else if session.canSetSessionPreset(.high) {
            session.sessionPreset = .high
        }

        if previous == nil {
            guard session.canAddOutput(video) else {
                session.removeInput(input)
                throw CameraFailure.unavailable
            }
            session.addOutput(video)
            guard session.canAddOutput(photos) else {
                session.removeOutput(video)
                session.removeInput(input)
                throw CameraFailure.unavailable
            }
            session.addOutput(photos)
            video.alwaysDiscardsLateVideoFrames = true
            video.setSampleBufferDelegate(self, queue: queue)
        }

        // Keep the capture and H.264 paths in an 8-bit native YUV format.
        let formats = [
            kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
            kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
        ]
        if let format = formats.first(where: { video.availableVideoPixelFormatTypes.contains($0) }) {
            video.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: format]
        }
    }

    func configureMicrophone(enabled: Bool) {
        let allowed = enabled && AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        guard allowed != (microphone != nil) else { return }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        if let microphone {
            audio.setSampleBufferDelegate(nil, queue: nil)
            session.removeOutput(audio)
            session.removeInput(microphone)
            self.microphone = nil
        } else if let device = AVCaptureDevice.default(for: .audio),
            let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input)
        {
            session.addInput(input)
            guard session.canAddOutput(audio) else {
                session.removeInput(input)
                return
            }
            session.addOutput(audio)
            audio.setSampleBufferDelegate(self, queue: queue)
            microphone = input
        }
    }

    func flip() {
        guard active, case .idle = capture, let camera else { return }
        do {
            try configureCamera(position: camera.device.position == .front ? .back : .front)
        } catch {
            report(error)
        }
    }

    func setOrientation(_ value: UIInterfaceOrientation) {
        guard value != .unknown, value != orientation else { return }
        orientation = value
        if case .recording = capture { return }  // The movie dimensions must stay constant.
        updateVideoRotation()
    }

    func updateVideoRotation() {
        guard let connection = video.connection(with: .video), connection.videoRotationAngle != rotation else { return }
        invalidatePreview()
        configureConnection(connection)
    }

    var rotation: CGFloat {
        let front = camera?.device.position == .front
        switch orientation {
        case .portraitUpsideDown: return 270
        case .landscapeLeft: return front ? 0 : 180
        case .landscapeRight: return front ? 180 : 0
        default: return 90
        }
    }

    func configureConnection(_ connection: AVCaptureConnection?) {
        guard let connection else { return }
        if connection.isVideoRotationAngleSupported(rotation) {
            connection.videoRotationAngle = rotation
        }
        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = camera?.device.position == .front
        }
    }

    func configureZoom(for device: AVCaptureDevice) {
        // Virtual cameras express zoom relative to their widest physical lens.
        let ultraWide = device.constituentDevices.contains { $0.deviceType == .builtInUltraWideCamera }
        let crossover = device.virtualDeviceSwitchOverVideoZoomFactors.first?.doubleValue ?? 1
        zoomBase = ultraWide ? CGFloat(crossover) : 1
        let limits = device.minAvailableVideoZoomFactor...device.maxAvailableVideoZoomFactor
        let options = [CGFloat(0.5), 1, 2].filter { factor in
            (factor >= 1 || ultraWide) && limits.contains(factor * zoomBase)
        }
        publish { $0.zooms = options }
        setZoom(1)
    }

    func setZoom(_ factor: CGFloat) {
        guard let device = camera?.device, factor.isFinite else { return }
        let value = min(
            device.maxAvailableVideoZoomFactor,
            max(device.minAvailableVideoZoomFactor, factor * zoomBase))
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            device.videoZoomFactor = value
            let actual = device.videoZoomFactor / zoomBase
            publish { $0.zoom = actual }
        } catch {
            report(error)
        }
    }

    func setFlash(_ enabled: Bool) {
        flash = enabled
        if case .recording = capture { setTorch(enabled) }
    }

    func setTorch(_ enabled: Bool) {
        guard let device = camera?.device, device.hasTorch else { return }
        let mode: AVCaptureDevice.TorchMode = enabled ? .on : .off
        guard device.isTorchModeSupported(mode), device.torchMode != mode else { return }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            device.torchMode = mode
        } catch {
            report(error)
        }
    }
}

// MARK: - Photo and movie delivery

extension CaptureBackend: AVCapturePhotoCaptureDelegate {
    func takePhoto() {
        guard case .idle = capture else { return }
        guard active, videoSize != nil, session.isRunning, !session.isInterrupted,
            let connection = photos.connection(with: .video), connection.isActive,
            photos.availablePhotoCodecTypes.contains(.jpeg)
        else {
            deliver(.failure(CameraFailure.unavailable), movie: false)
            return
        }
        configureConnection(connection)
        let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
        if flash, camera?.device.isFlashAvailable == true, photos.supportedFlashModes.contains(.on) {
            settings.flashMode = .on
        }
        capture = .photo(settings.uniqueID)
        photoData = nil
        publish { $0.isBusy = true }
        photos.capturePhoto(with: settings, delegate: self)
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let id = photo.resolvedSettings.uniqueID
        let result = Result<Data, Error> {
            if let error { throw error }
            guard let data = photo.fileDataRepresentation() else { throw CameraFailure.photo }
            return data
        }
        enqueue { backend in
            guard case .photo(id) = backend.capture else { return }
            backend.photoData = result
        }
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput, didFinishCaptureFor settings: AVCaptureResolvedPhotoSettings,
        error: Error?
    ) {
        let id = settings.uniqueID
        enqueue { backend in
            guard case .photo(id) = backend.capture else { return }
            let result = Result<URL, Error> {
                if let error { throw error }
                guard let photoData = backend.photoData else { throw CameraFailure.photo }
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent(UUID().uuidString)
                    .appendingPathExtension("jpg")
                try photoData.get().write(to: url, options: .atomic)
                return url
            }
            backend.photoData = nil
            backend.capture = .idle
            backend.deliver(result, movie: false)
        }
    }

    func startRecording() {
        guard case .idle = capture else { return }
        guard active, let size = videoSize, session.isRunning, !session.isInterrupted else {
            deliver(.failure(CameraFailure.unavailable), movie: true)
            return
        }
        // Permission may have changed since preview started. Only open an
        // already-authorized microphone while capturing a movie.
        publish { $0.isBusy = true }
        configureMicrophone(enabled: true)
        do {
            guard session.isRunning, !session.isInterrupted else { throw CameraFailure.unavailable }
            let movie = try CameraMovieWriter(
                width: size.width, height: size.height,
                includeAudio: microphone != nil)
            capture = .recording(movie)
            setTorch(flash)
            publish { engine in
                engine.isRecording = true
                engine.isBusy = false
            }
        } catch {
            configureMicrophone(enabled: false)
            deliver(.failure(error), movie: true)
        }
    }

    func finishRecording(error: Error? = nil) {
        guard case let .recording(movie) = capture else { return }
        capture = .finishing
        setTorch(false)
        publish { engine in
            engine.isBusy = true
            engine.isRecording = false
        }
        configureMicrophone(enabled: false)
        updateVideoRotation()
        movie.finish(error: error) { result in
            self.enqueue { backend in
                backend.capture = .idle
                backend.deliver(result, movie: true)
            }
        }
    }

    private func deliver(_ result: Result<URL, Error>, movie: Bool) {
        DispatchQueue.main.async { [weak owner] in
            owner?.isBusy = false
            if let callback = owner?.onCapture {
                callback(result, movie)
            } else if case let .success(url) = result {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }
}

// MARK: - Live preview

extension CaptureBackend: AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput, didOutput sample: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard active, !session.isInterrupted else { return }
        let isVideo = output === video
        if isVideo {
            guard let buffer = CMSampleBufferGetImageBuffer(sample) else { return }
            // A pending buffer can still have the previous orientation.
            let size = (width: CVPixelBufferGetWidth(buffer), height: CVPixelBufferGetHeight(buffer))
            let portrait = connection.videoRotationAngle == 90 || connection.videoRotationAngle == 270
            guard (size.height > size.width) == portrait else { return }
            videoSize = size
        }
        if case let .recording(movie) = capture {
            do {
                try movie.append(sample, isVideo: isVideo)
            } catch {
                finishRecording(error: error)
            }
        }
        guard isVideo, let buffer = CMSampleBufferGetImageBuffer(sample) else { return }

        // Keep at most one camera buffer between capture and display, even if
        // Core Image or the main queue is temporarily slower than the camera.
        guard previewSlot.wait(timeout: .now()) == .success else { return }
        let delta = Int(rotation - connection.videoRotationAngle) * (connection.isVideoMirrored ? -1 : 1)
        renderer.async { [context, effect, previewSlot, previewID, weak owner] in
            let image = autoreleasepool { () -> CGImage? in
                var input = CIImage(cvPixelBuffer: buffer)
                switch (delta + 360) % 360 {
                case 90: input = input.oriented(.right)
                case 180: input = input.oriented(.down)
                case 270: input = input.oriented(.left)
                default: break
                }
                let scale = min(1, 1024 / max(input.extent.width, input.extent.height))
                input = input.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
                let filtered = EffectRenderer.apply(effect, to: input)
                return context.createCGImage(filtered, from: input.extent.integral)
            }
            DispatchQueue.main.async {
                defer { previewSlot.signal() }
                guard let owner, owner.previewID == previewID else { return }
                owner.frame = image
                if owner.ready != (image != nil) { owner.ready = image != nil }
            }
        }
    }
}
