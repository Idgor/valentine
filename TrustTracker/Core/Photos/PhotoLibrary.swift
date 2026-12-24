import Photos

enum PhotoLibrary {
    static func authorize(_ level: PHAccessLevel) async -> Bool {
        var status = PHPhotoLibrary.authorizationStatus(for: level)
        if status == .notDetermined {
            status = await PHPhotoLibrary.requestAuthorization(for: level)
        }
        return status == .authorized || status == .limited
    }

    static func save(_ data: Data) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            let asset = PHAssetCreationRequest.forAsset()
            asset.addResource(with: .photo, data: data, options: nil)
        }
    }
}
