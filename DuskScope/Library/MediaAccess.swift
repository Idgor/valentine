import AVFoundation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct MediaTransfer: Transferable, Sendable {
    let url: URL
    let isVideo: Bool

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { incoming in
            try copy(incoming.file, video: true)
        }
        FileRepresentation(importedContentType: .image) { incoming in
            try copy(incoming.file, video: false)
        }
    }

    private static func copy(_ input: URL, video: Bool) throws -> MediaTransfer {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString)
            .appendingPathExtension(input.pathExtension)
        try FileManager.default.copyItem(at: input, to: url)
        return MediaTransfer(url: url, isVideo: video)
    }
}

enum MediaAccess {
    static func requestCaptureAccess() async {
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            _ = await AVCaptureDevice.requestAccess(for: .video)
        }
        if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
            _ = await AVCaptureDevice.requestAccess(for: .audio)
        }
    }

    static func save(_ file: URL, video: Bool) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        if status == .restricted { throw MediaError.photosRestricted }
        guard status == .authorized || status == .limited else { throw MediaError.photosDenied }
        try await PHPhotoLibrary.shared().performChanges {
            let creation = PHAssetCreationRequest.forAsset()
            creation.addResource(with: video ? .video : .photo, fileURL: file, options: nil)
        }
    }
}
