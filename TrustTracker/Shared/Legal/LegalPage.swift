import Foundation

enum LegalPage: String, Identifiable {
    case terms = "Terms of Use"
    case privacy = "Privacy Policy"
    case support = "Support"

    typealias Topic = (title: String, text: String)

    var id: String { rawValue }

    var sections: [Topic] {
        switch self {
        case .terms: Self.termsOfUse
        case .privacy: Self.privacyPolicy
        case .support: Self.supportTopics
        }
    }

    private static let termsOfUse: [Topic] = [
        (
            "Using Trust Tracker",
            """
            Trust Tracker is free to use. Analytics shows sample profiles or, after you sign in, \
            your own follower and following lists. Chat provides help with the app. In Studio, you can remove \
            backgrounds, refine edges, choose any \
            background, use Eraser and Upscale, and reopen edits in History. There is no limit on \
            how many times you can save or share your photos. The daily limit below applies only \
            to online edits. The Privacy Policy explains when images leave your device.
            """
        ),
        (
            "Your photos and permissions",
            """
            You keep the rights you have in your photos. Use only images you have the right to edit. \
            Before sending a photo to an online service or sharing a result, obtain any permissions \
            required from the rights holder and the people pictured. You are responsible for what you \
            submit and publish. Do not use the app to violate anyone’s privacy or misrepresent an \
            edited image as an authentic record.
            """
        ),
        (
            "Online editing and daily limit",
            """
            Eraser and Upscale need an internet connection and your permission to send images for \
            processing. Together, these tools allow up to 50 successful edits per calendar day on \
            this device. An edit counts when the app applies it, even if you later undo it or do not \
            save it. A failed request does not count. You can continue using offline tools at any time.
            """
        ),
        (
            "Image size and quality",
            """
            Upscale targets 2× or 4× the working image size, up to 4,096 pixels on the longer side. \
            The app may resize or crop the result to fit. A larger image does not guarantee more \
            detail. Check the edges, faces and small details before saving or sharing.
            """
        ),
        (
            "Results and responsibility",
            """
            Automated edits can remove the wrong area or create details that were never in the photo. \
            Google Gemini may also refuse some content. Review results before relying on them or \
            sharing them. Online tools may be unavailable if the connection or the service fails. \
            Keep separate copies of important originals and exports. Nothing in these terms limits \
            consumer rights or liability that cannot be excluded by law.
            """
        ),
        (
            "Contact",
            "Questions about these Terms of Use or Trust Tracker? Email the developer at \(AppConfig.supportEmail)."
        ),
    ]

    private static let privacyPolicy: [Topic] = [
        (
            "Analytics, account data and Chat",
            """
            Sample profiles need no sign-in and contain made-up data. If you choose to sign in, \
            you do so on the official website inside the app: the app never sees your password. \
            The sign-in session is stored encrypted in the iOS Keychain on this device. The app \
            then reads your profile, follower and following lists from your account and saves \
            them in the app's on-device database. These lists are not uploaded to our servers \
            or shared with anyone. Signing out deletes them and the session. \
            Chat asks for permission before sending your question and up to three recent exchanges \
            through api.monopolapps.com to an AI service. It does not attach your photos or profile. \
            The conversation stays in memory on your device until you clear it or the app closes. \
            Clearing the chat cannot recall messages already sent. Do not share passwords or personal details.
            """
        ),
        (
            "Editing on your device",
            """
            Trust Tracker does not require an app account. Apple’s Vision framework identifies the \
            foreground for background removal on your device, even offline. Manual refinements, \
            background changes, previews and export rendering also run locally. These steps do not \
            send your photo to the online editing service.
            """
        ),
        (
            "Access to Photos",
            """
            To choose a photo, Trust Tracker requests read and write access to Photos and accepts \
            limited access. The editor loads the picture you select in the photo picker. To save a \
            result, the app checks permission to add photos. You can restrict or revoke access in \
            iOS Settings under Privacy & Security → Photos. This can prevent importing or saving \
            photos but does not delete existing copies.
            """
        ),
        (
            "What History stores",
            """
            Save writes a copy to Photos and normally adds an entry to History on this device. \
            The entry contains your working image, a preview, the date, background choice and \
            editing mode. It may also include the original image and a foreground mask. The app \
            marks its History folder for exclusion from backups. Keep your own copies of originals.
            """
        ),
        (
            "Deleting an edit",
            """
            History entries have no automatic expiry. In History, press and hold a thumbnail, choose \
            Delete and confirm to remove that entry and its files. Delete copies in Photos separately. \
            Removing a photo from Photos does not remove its History entry. Neither action recalls \
            copies already sent to other people or services.
            """
        ),
        (
            "Permission for online edits",
            """
            Eraser and Upscale are optional. Before the first online edit, the app asks for your \
            permission to send an image to our server for processing with Google Gemini. Cancel \
            stops the request. Allow applies to both tools at this server address on this device. \
            Later edits you start can send other photos without another prompt. If the server \
            address changes, the app asks again. To avoid further uploads, use only offline tools.
            """
        ),
        (
            "How online edits work",
            """
            The app sends a compressed JPEG, editing instructions and the requested size over HTTPS \
            to api.monopolapps.com. Our server can see your IP address and forwards the editing \
            request to Google Gemini (Google LLC). Eraser marks the selected area and includes \
            surrounding pixels. If that region covers 85% or more of the image, Eraser sends the \
            whole working image. Upscale sends the whole working image, even parts hidden by a \
            local background change. The app checks the request status and downloads the result. \
            Deleting an edit on your device does not delete data held by the processing services. \
            Google handles data under its own terms and privacy policy.
            """
        ),
        (
            "Temporary files and sharing",
            """
            Trust Tracker uses temporary files for editing steps and for the image you share. It \
            attempts to remove these files when the editing steps are released or sharing ends. \
            If you share an image, the app or recipient you choose may keep a separate copy. Photos \
            may also sync saved images according to your iCloud settings.
            """
        ),
        (
            "Preferences and daily usage",
            """
            Trust Tracker stores your onboarding progress, which tool hints you have seen, your \
            preferred save format and the approved server address on this device. If you sign in, \
            it also stores your profile and follower lists on this device. It also stores \
            the date and count of successful online edits to apply the daily limit. Saving or \
            sharing a photo does not use that allowance.
            """
        ),
        (
            "App Store links",
            """
            Rate App opens the review page in the App Store. Share App lets you send a link to \
            the app’s App Store page. Neither action includes your photos. \
            If you share a link, the destination you choose handles that link.
            """
        ),
        (
            "Contact",
            "Questions about this Privacy Policy or your data? Email the developer at \(AppConfig.supportEmail)."
        ),
    ]

    private static let supportTopics: [Topic] = [
        ("Contact", "Email the developer at \(AppConfig.supportEmail)."),
        (
            "Account and data",
            """
            Sign in from Analytics or Settings to load your own follower and following lists. \
            The session is kept in the iPhone Keychain. If it expires, sign in again to refresh \
            your lists. Sample data is available without a sign-in. Signing out removes the \
            session and the lists from this device.
            """
        ),
        (
            "Photo access",
            "To change access, open iOS Settings and choose Privacy & Security → Photos → Trust Tracker."
        ),
        (
            "Photo editing",
            """
            For the best cut-out, choose a clear subject with a distinct background. Use Refine to \
            erase or restore edges. Hold Compare to see the original. When you reopen an Eraser \
            edit from History, Compare shows the saved result, not the photo before erasing.
            """
        ),
        (
            "Saving and sharing",
            """
            In Settings, choose PNG, JPG or Ask every time. Use PNG with a transparent background \
            to keep the cut-out transparent. Object Eraser always saves a JPG. If you see a message \
            that History could not be updated after a save, check Photos for your copy.
            """
        ),
        (
            "Online editing",
            """
            If Eraser or Upscale cannot finish, check your internet connection. These tools share \
            a limit of 50 successful edits per day on this device. After reaching the limit, try \
            again the next day. Removing a background, refining an edge, saving and sharing do \
            not count toward the limit.
            """
        ),
    ]
}
