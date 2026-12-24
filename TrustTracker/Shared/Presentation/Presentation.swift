import SwiftUI

struct Notice {
    let text: String
    var detail: String?
    var primary = "OK"
    var cancel: String?
    var action: () -> Void = {}

    static let photos = Notice(
        text: "Allow access to Photos in Settings to choose a picture.",
        primary: "Open Settings", cancel: "Cancel", action: openSettings)
    static let write = Notice(
        text: "Allow access to Photos in Settings to save a picture.",
        primary: "Open Settings", cancel: "Cancel", action: openSettings)
    static let noSubject = Notice(text: "We couldn't find the main subject. Try another photo.")
    static let connection = Notice(text: "Something went wrong. Please check your connection and try again.")
    static let quota = Notice(text: "You've reached today's limit. Try again tomorrow")
    static let saveError = Notice(text: "Couldn't save this photo. Please try again.")
    static let editError = Notice(text: "Couldn't complete this edit. Please try again.")

    static func aiConsent(action: @escaping () -> Void) -> Notice {
        Notice(
            text: "Allow Google Gemini to process your photos?",
            detail:
                "Eraser sends your selection and nearby areas, sometimes the whole photo. Upscale sends the "
                + "whole photo, including any hidden background. Both use Google Gemini through our server. "
                + "Allow applies to future edits with both tools on this device. Other edits stay on your device.",
            primary: "Allow", cancel: "Cancel", action: action)
    }

    private static func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

@MainActor
final class Presentation: ObservableObject {
    @Published var notice: Notice?
}
