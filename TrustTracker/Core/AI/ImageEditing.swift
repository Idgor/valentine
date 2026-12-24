import UIKit

enum ImageProviderError: Error, Equatable {
    case dailyLimit
    case notConfigured
    case busy
    case invalidImage
    case invalidSelection
    case invalidFactor
    case encodingFailed
    case timeout
    case network
    case http(Int)
    case invalidResponse
    case failed
    case renderingFailed
}

typealias ApplyImageEdit = @MainActor (UIImage) async throws -> Void

protocol ImageEditing: Actor {
    nonisolated var isConfigured: Bool { get }
    func erase(image: UIImage, selection: UIImage, apply: ApplyImageEdit) async throws
    func upscale(image: UIImage, factor: Int, apply: ApplyImageEdit) async throws
}
