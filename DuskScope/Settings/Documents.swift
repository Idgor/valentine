import SwiftUI

enum AppLinks {
    private static func value(_ key: String) -> String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String, !value.isEmpty else { return nil }
        return value
    }

    static let email = value("SupportEmail")

    private static var productPage: URL? {
        guard let id = value("AppStoreID"), id.allSatisfy(\.isNumber) else { return nil }
        return URL(string: "https://apps.apple.com/app/id\(id)")
    }

    static var store: URL? {
        productPage ?? URL(string: "https://apps.apple.com/search?term=DuskScope")
    }

    static var review: URL? {
        productPage?.appending(queryItems: [URLQueryItem(name: "action", value: "write-review")])
    }

    static var mail: URL? { email.flatMap { URL(string: "mailto:\($0)") } }
}

enum Document: String, Identifiable {
    case privacy = "Privacy Policy"
    case terms = "Terms of Use"
    case support = "Support"

    var id: Self { self }
    var sections: [(String, String)] {
        switch self {
        case .privacy:
            [
                (
                    "Last updated: December 24, 2026",
                    """
                    DuskScope processes photos and videos on your iPhone or iPad. Capturing, importing or editing a \
                    file does not send it to us. In this policy, “we” and “us” refer to the developer listed on \
                    DuskScope’s App Store page.
                    """
                ),
                (
                    "Accounts, advertising and tracking",
                    """
                    You do not need an account to use DuskScope. Editing does not require your name, email address, \
                    contacts or location. The app does not use advertising networks or third-party analytics tools, \
                    build advertising profiles or track you across apps and websites. We do not sell your personal \
                    information.
                    """
                ),
                (
                    "Camera and microphone",
                    """
                    When you tap Set up access, DuskScope asks for camera and microphone permissions. The camera \
                    provides a live preview and captures photos and videos. The microphone lets you include sound in \
                    videos you shoot. If you decline microphone access, you can record silent videos. If you decline \
                    camera access, you can still edit files you select from Photos.
                    """
                ),
                (
                    "Choosing and saving files",
                    """
                    The system photo picker gives DuskScope access to the items you choose, without granting read \
                    access to your entire library. If an item is stored in iCloud, Apple may download it to your \
                    device. When you choose Save to Photos, DuskScope requests permission to add a copy of the \
                    result. It does not overwrite your original.
                    """
                ),
                (
                    "What History stores",
                    """
                    When you create or import a photo, History keeps a local copy of the source image so you can \
                    adjust the effect later. For a video, it keeps the processed movie, including any audio. Each \
                    entry also contains a thumbnail, creation date and effect settings. An imported file may contain \
                    personal information, including faces, voices or location details embedded by the original \
                    camera.
                    """
                ),
                (
                    "Preferences and Keychain",
                    """
                    DuskScope remembers whether you completed the introduction and which effect you last selected. A \
                    separate marker in the device’s Keychain helps prevent repeated requests to rate the app after \
                    your first photo. It does not record your rating or contain your media. The marker may remain on \
                    the same device after you reinstall the app.
                    """
                ),
                (
                    "Retention and deletion",
                    """
                    History keeps each entry until you delete it or remove the app and its data. Offloading the app \
                    may preserve these files. Deleting an entry removes its local file and edit settings, but does \
                    not erase the original in Photos, a backup or copies you have shared. Manage those copies \
                    separately. DuskScope also creates temporary files during processing and export and attempts to \
                    remove them when those operations finish.
                    """
                ),
                (
                    "Sharing and Apple services",
                    """
                    When you share a result, the system share sheet passes the file to the app or recipient you \
                    select. That service may store or forward it under its own terms. Depending on your settings, \
                    iCloud Photos may sync exports and device backups may include History. Apple’s privacy policy \
                    covers these services, App Store reviews and optional diagnostic reporting. DuskScope does not \
                    operate a separate cloud library.
                    """
                ),
                (
                    "Email support",
                    """
                    Tapping Support opens your email app if available. DuskScope does not send a message \
                    automatically. If you email us, we and our email provider receive your address, message and any \
                    attachments. We use this information to handle your request and retain it as needed to resolve \
                    the issue or meet legal obligations. Please avoid including sensitive material.
                    """
                ),
                (
                    "Security and permissions",
                    """
                    DuskScope relies on the operating system’s protections for app storage and the Keychain. No \
                    device or backup is completely secure. Use a device passcode and review your backup settings. \
                    You can change permissions in your device’s Settings. Revoking a permission does not erase files \
                    you already imported.
                    """
                ),
                (
                    "Your privacy rights",
                    """
                    You can ask what personal information we hold about you and request a copy, correction or \
                    deletion. Depending on applicable law, you may also have rights to data portability, to restrict \
                    or object to processing, to withdraw consent and to complain to a data protection authority. To \
                    make a request, use the email below. We cannot retrieve files stored only on your device.
                    """
                ),
                (
                    "Children’s privacy",
                    """
                    We do not knowingly collect personal information from children through the app. If you believe a \
                    child has sent us personal information without the required permission, contact us so we can \
                    review the matter and remove the information where appropriate.
                    """
                ),
                (
                    "Changes to this policy",
                    """
                    We will update this policy in the app if our practices change, revise the date above and provide \
                    any additional notice required by law.
                    """
                ),
            ]
        case .terms:
            [
                (
                    "Last updated: December 24, 2026",
                    """
                    These Terms of Use govern your use of DuskScope, a camera and media editor for iPhone and iPad. \
                    They form an agreement between you and the developer identified on DuskScope’s App Store page \
                    (“we” or “us”). By using DuskScope, you agree to these terms. If you do not agree, do not use \
                    the app.
                    """
                ),
                (
                    "Who may use DuskScope",
                    """
                    You must be legally able to agree to these terms. If the law where you live requires a parent or \
                    legal guardian to consent to your use of the app, obtain that consent before using it. You are \
                    responsible for how you use DuskScope and for complying with the laws that apply to your \
                    recordings.
                    """
                ),
                (
                    "License to use the app",
                    """
                    We grant you a limited, nonexclusive license to install and use DuskScope on Apple devices you \
                    own or control, subject to the applicable App Store usage rules. These terms supplement the \
                    license agreement that applies to your App Store download. They do not transfer ownership of the \
                    app to you or limit rights that the applicable license or law expressly gives you.
                    """
                ),
                (
                    "Intellectual property",
                    """
                    We and our licensors retain our rights in the app’s software, interface, artwork and other \
                    materials. Third-party components remain subject to their respective licenses. You may not sell, \
                    sublicense, redistribute or reverse engineer the app, extract its artwork for reuse or remove \
                    ownership notices, except as permitted by applicable law or the relevant license. These \
                    restrictions do not prevent you from sharing your own edits.
                    """
                ),
                (
                    "Your photos, videos and audio",
                    """
                    You retain any rights you have in the content you capture, import and edit. We do not claim \
                    ownership of your media or require a license to publish it. You authorize the app to copy, \
                    process and store files on your device as needed to perform the actions you request. Applying an \
                    effect does not give you rights to someone else’s work, likeness or voice.
                    """
                ),
                (
                    "What the effects actually do",
                    """
                    All effects are visual simulations. Night Vision recolors existing image detail. It cannot \
                    reveal a scene the camera did not capture. Thermal, Infrared and White-hot use image brightness \
                    and color, not infrared sensors. A bright area in a Thermal image does not indicate a measured \
                    temperature. LiDAR does not perform a depth scan, UV Light does not detect ultraviolet radiation \
                    and X-Ray cannot see through opaque objects.
                    """
                ),
                (
                    "Safety and accuracy",
                    """
                    Filters can hide details or create apparent edges and patterns that are absent from the \
                    original. Do not rely on DuskScope for medical assessment, navigation, security, emergency \
                    response, equipment inspection or any decision involving health or safety. Do not present an \
                    edited image as a sensor reading, a diagnosis or an unaltered record of events.
                    """
                ),
                (
                    "Responsible recording and sharing",
                    """
                    Obtain any permissions needed to record people, conversations, private spaces or protected \
                    works. Check for bystanders, background audio and private details before sharing. Do not use \
                    DuskScope for unlawful surveillance, harassment, impersonation, fraud or infringement of another \
                    person’s privacy or intellectual property rights. Do not rely on filters such as Blur or Pixel \
                    to make someone unrecognizable.
                    """
                ),
                (
                    "History and file management",
                    """
                    History stores a local copy of the source photo or the processed video. It is not a permanent \
                    backup. Keep separate copies of originals and results you want to preserve, especially before \
                    deleting entries, removing the app or changing devices. Check exported files before discarding \
                    the originals. Deleting an entry does not withdraw copies you already saved to Photos or sent to \
                    other people.
                    """
                ),
                (
                    "Device features and other services",
                    """
                    Camera lenses, flash, zoom, audio and export options depend on your device, permissions, file \
                    format and available storage. Your use of Photos, the App Store, email and sharing destinations \
                    may be subject to separate terms. We do not control what those services or recipients do with \
                    files you send. Our Privacy Policy explains how DuskScope handles information.
                    """
                ),
                (
                    "Warranties and consumer rights",
                    """
                    To the extent permitted by law, DuskScope is provided “as is” and “as available.” We do not \
                    guarantee uninterrupted operation, compatibility with every file or device, or a particular \
                    visual result. Nothing in these terms excludes statutory warranties, remedies or consumer rights \
                    that cannot lawfully be excluded.
                    """
                ),
                (
                    "Limits of liability",
                    """
                    To the extent permitted by applicable law, we are not liable for indirect or consequential \
                    losses arising from your use of the app. This limitation does not apply to fraud, death or \
                    personal injury caused by negligence, or any other liability that the law does not allow us to \
                    exclude or limit.
                    """
                ),
                (
                    "Ending your use",
                    """
                    You may stop using DuskScope at any time. To remove the app and its local History, delete the \
                    app from your device. This does not cancel obligations that arose before you stopped using it. \
                    The provisions on ownership and limits of liability continue to apply to your past use of \
                    DuskScope.
                    """
                ),
                (
                    "Changes to these terms",
                    """
                    We may revise these terms to reflect changes in the app or applicable law. We will publish the \
                    revised text in DuskScope, update the date above and provide any notice or obtain any consent \
                    required by law. If you do not agree to the revised terms, stop using the app.
                    """
                ),
            ]
        case .support:
            [
                (
                    "Can’t open the camera?",
                    "In Settings, allow Camera access for DuskScope. Allow Microphone access to record sound. If a lens is unavailable on your device, its zoom option won’t appear."
                ),
                (
                    "Edit an existing file",
                    "Tap Upload on the home screen, pick a photo or video, then choose an effect. In the camera, tap the photo icon to import with the current effect. You don’t need to grant full library access."
                ),
                (
                    "Save or share",
                    "Choose a capture in History, then tap Save to Photos or the share icon. Check Photos access and free storage if a save fails."
                ),
                (
                    "Where are my files?",
                    "History lives inside DuskScope on this device. Deleting the app removes its local library. Save any captures you want to keep first."
                ),
            ]
        }
    }
}

struct DocumentView: View {
    let document: Document
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ForEach(document.sections, id: \.0) { heading, body in
                        section(heading, body)
                    }
                    if let email = AppLinks.email {
                        section("Contact", "Questions about DuskScope or this page? Email the developer at \(email).")
                    }
                    if document == .support, let url = URL(string: UIApplication.openSettingsURLString) {
                        Link(destination: url) {
                            Text("Open device settings").foregroundStyle(Color.heatAccent)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .textSelection(.enabled)
                .padding(22)
                .frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(Color.canvas.ignoresSafeArea())
            .navigationTitle(document.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Done") {
                    TapFeedback.light.play()
                    dismiss()
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func section(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.headline)
            Text(body).font(.body).foregroundStyle(Color.muted).lineSpacing(3)
        }
    }
}
