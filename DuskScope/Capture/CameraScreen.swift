import AVFoundation
import PhotosUI
import SwiftData
import SwiftUI

struct CameraScreen: View {
    @StateObject private var camera = CameraEngine()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @AppStorage("lastEffect") private var recent: Effect = .night
    @State private var effect: Effect
    @State private var mode = CaptureMode.photo
    @State private var flash = false
    @State private var recordingStart = Date.now
    @State private var authorization = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var cameraAvailable = AVCaptureDevice.default(for: .video) != nil
    @State private var orientation: UIInterfaceOrientation = .portrait
    @State private var selection: PhotosPickerItem?
    @State private var flow = CaptureFlow()
    @State private var showingPicker = false
    @State private var choosingEffect = false

    init(initial: Effect) {
        _effect = State(initialValue: initial)
    }

    private var canUseCamera: Bool { cameraAvailable && authorization == .authorized }
    private var locked: Bool { camera.isRecording || camera.isBusy }

    var body: some View {
        GeometryReader { proxy in
            let compact = proxy.size.height < 495
            VStack(spacing: compact ? 4 : 10) {
                toolbar
                viewfinder
                CaptureControls(
                    mode: $mode, recording: camera.isRecording, ready: camera.ready,
                    compact: compact, shutter: capture, pick: { showingPicker = true }, flip: flip
                )
                .disabled(camera.isBusy)
                .frame(maxWidth: 495)
                .padding(.vertical, compact ? 0 : 6)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: proxy.size, initial: true) { _, _ in
                orientation = currentOrientation
                camera.setOrientation(orientation)
            }
        }
        .background(Color.canvas.ignoresSafeArea())
        .capturePresentation(flow, onDismiss: startCamera)
        .onAppear {
            camera.onCapture = { response, video in
                switch response {
                case .success(let url):
                    camera.stop()
                    flow.process(.camera(MediaTransfer(url: url, isVideo: video)), effect: effect, context: context)
                case .failure(let error): camera.errorMessage = error.localizedDescription
                }
            }
            startCamera()
        }
        .onDisappear {
            camera.stop()
            camera.onCapture = nil
        }
        .onChange(of: phase) { _, phase in
            if phase == .active { startCamera() }
            if phase == .background { camera.stop() }
        }
        .onChange(of: camera.hasFlash) { _, supported in
            if !supported && flash {
                flash = false
                camera.setFlash(false)
            }
        }
        .onChange(of: camera.isRecording) { _, recording in
            if recording { recordingStart = .now }
        }
        .photosPicker(isPresented: $showingPicker, selection: $selection, matching: .any(of: [.images, .videos]))
        .onChange(of: showingPicker) { _, shown in
            if shown { camera.stop() } else { startCamera() }
        }
        .onChange(of: selection) { _, picked in
            guard let picked else { return }
            selection = nil
            camera.stop()
            flow.process(.library(picked), effect: effect, context: context)
        }
        .onChange(of: flow.processing) { _, title in
            if title == nil && flow.result == nil { startCamera() }
        }
        .onChange(of: camera.errorMessage) { _, message in
            guard let message else { return }
            flow.errorMessage = message
            camera.errorMessage = nil
        }
        .sheet(isPresented: $choosingEffect) {
            EffectPicker { option in
                effect = option
                recent = option
                camera.setEffect(option)
                choosingEffect = false
            }
            .presentationDragIndicator(.visible)
        }
    }

    private var toolbar: some View {
        HStack {
            ScopeButton(symbol: .close, label: "Close camera") { dismiss() }
                .disabled(locked)
                .opacity(locked ? 0.4 : 1)
            Spacer()
            if camera.isRecording {
                HStack(spacing: 7) {
                    Circle().fill(.red).frame(width: 10, height: 10)
                    Text(recordingStart, style: .timer).monospacedDigit().fixedSize()
                }
                .font(.headline)
            } else {
                Button {
                    choosingEffect = true
                } label: {
                    HStack(spacing: 8) {
                        effect.icon(size: 21).foregroundStyle(effect.color)
                        Text(effect.name).font(.scopeLabel(17)).lineLimit(1).minimumScaleFactor(0.7)
                        Image(systemName: "chevron.down").font(.caption.bold())
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(Color.surface, in: Capsule())
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .foregroundStyle(.white)
                .disabled(camera.isBusy)
                .accessibilityHint("Change effect")
            }
            Spacer()
            ScopeButton(
                symbol: flash ? .flash : .noFlash, label: flash ? "Disable flash" : "Enable flash",
                tint: flash ? .heatAccent : .white, feedback: camera.isRecording ? .none : .selection
            ) {
                flash.toggle()
                camera.setFlash(flash)
            }
            .disabled(!camera.hasFlash || camera.isBusy)
            .opacity(camera.hasFlash ? 1 : 0.4)
        }
    }

    private var viewfinder: some View {
        Color.black
            .overlay {
                if !canUseCamera {
                    unavailable
                } else if let frame = camera.frame {
                    Image(decorative: frame, scale: 1).resizable().scaledToFill().allowsHitTesting(false)
                } else {
                    ProgressView()
                }
            }
            .overlay(alignment: .bottom) {
                if camera.ready {
                    HStack(spacing: 0) {
                        ForEach(camera.zooms, id: \.self) { value in
                            let active = abs(camera.zoom - value) < 0.02
                            Button {
                                camera.setZoom(value)
                            } label: {
                                Text(value.formatted() + (active ? "×" : ""))
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(active ? Color.heatAccent : .white)
                                    .frame(width: 44, height: 44)
                                    .background(.white.opacity(active ? 0.14 : 0), in: Circle())
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PressStyle(feedback: camera.isRecording || active ? .none : .selection))
                            .accessibilityLabel("Zoom \(value.formatted())×")
                            .accessibilityAddTraits(active ? .isSelected : [])
                        }
                    }
                    .padding(4)
                    .background(.black.opacity(0.65), in: Capsule())
                    .padding(14)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(.white.opacity(0.12)).allowsHitTesting(false))
    }

    private var unavailable: some View {
        ZStack {
            CoverArt(name: effect.artwork)
            Color.black.opacity(0.67)
            ViewThatFits(in: .vertical) {
                VStack(spacing: 14) {
                    Image(systemName: "camera.fill").font(.title2)
                    Text(cameraAvailable ? "Camera access is off" : "Camera unavailable").font(.title2.bold())
                    Text("Choose a photo or video from your library to apply \(effect.name).")
                        .font(.subheadline).foregroundStyle(.white.opacity(0.85))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 275)
                    accessButton
                }
                .padding(20)
                .fixedSize(horizontal: false, vertical: true)
                accessButton
            }
        }
    }

    private var accessButton: some View {
        Button {
            if cameraAvailable, let url = URL(string: UIApplication.openSettingsURLString) {
                openURL(url)
            } else {
                showingPicker = true
            }
        } label: {
            Text(cameraAvailable ? "Open Settings" : "Choose from Photos")
                .font(.headline)
                .foregroundStyle(Color.heatAccent)
                .padding(.horizontal, 18)
                .frame(minHeight: 48)
                .background(.ultraThinMaterial, in: Capsule())
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private var currentOrientation: UIInterfaceOrientation {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) else { return .portrait }
        if #available(iOS 26.0, *) { return scene.effectiveGeometry.interfaceOrientation }
        return scene.interfaceOrientation
    }

    private func startCamera() {
        guard phase == .active, flow.processing == nil, !showingPicker, flow.result == nil else { return }
        authorization = AVCaptureDevice.authorizationStatus(for: .video)
        cameraAvailable = AVCaptureDevice.default(for: .video) != nil
        if canUseCamera {
            orientation = currentOrientation
            camera.start(effect: effect, orientation: orientation)
        }
    }

    private func flip() {
        flash = false
        camera.setFlash(false)
        camera.flip()
    }

    private func capture() {
        if camera.isRecording {
            camera.stopRecording()
        } else if mode == .video {
            camera.startRecording()
        } else {
            camera.takePhoto()
        }
    }

}
