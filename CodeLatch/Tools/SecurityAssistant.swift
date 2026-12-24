import Foundation
import NaturalLanguage

#if canImport(FoundationModels)
    import FoundationModels
#endif

actor SecurityAssistant {
    private lazy var embedding = NLEmbedding.sentenceEmbedding(for: .english)
    private var lastOnlineExchange: (question: String, answer: String)?

    private static let instructions = """
        You are the CodeLatch assistant. Give concise practical advice about 2FA, passkeys, account safety and CodeLatch only. Reply in the user's language, using plain text and no more than 100 words. Never request or repeat passwords, keys, QR payloads, backup codes or verification codes. Do not generate credentials. Do not invent app features or offer to access the user's accounts. Redirect unrelated requests to account security.
        CodeLatch generates TOTP codes locally. Tap + for Scan QR code or Manual. Under Scan QR code, use Choose from Photos for a saved image. Tap an account to copy its current code. The account's ellipsis menu removes it. The side menu holds Password generator, Light and Dark, and Support. There is no cloud sync or recovery feature. Use the service's official recovery flow. Online AI is optional and does not have access to the vault.
        """

    static func containsCredentials(_ text: String) -> Bool {
        if text.contains(/(?i:otpauth(?:-migration)?:\/\/)|\b\d{3,4}[ -]?\d{3,4}\b/) { return true }
        if text.contains(/(?i:llm_totp_|\b(?:password|passcode|api[ _-]?key|secret|пароль)\s*[:=]\s*\S+)/) {
            return true
        }
        let base32 = /\b[A-Za-z2-7]{16,}\b|\b(?:[A-Za-z2-7]{4}[ -]){3,}[A-Za-z2-7]{4}\b/
        for match in text.matches(of: base32) {
            let candidate = match.output
            if candidate.contains(where: \.isNumber) || candidate == candidate.uppercased() { return true }
            if candidate == text && !candidate.contains(" ") { return true }
            let prefix = text[..<match.range.lowerBound]
            if prefix.contains(/(?i:\b(?:key|secret)(?:\s+is\b|\s*[:=])\s*$)/) { return true }
        }
        return false
    }

    static var canGenerate: Bool {
        #if canImport(FoundationModels)
            if #available(iOS 26.0, *) {
                return SystemLanguageModel.default.isAvailable
            }
        #endif
        return false
    }

    func reply(to question: String, previous: String?, online: Bool) async -> String {
        let context = lastOnlineExchange
        lastOnlineExchange = nil
        guard !Self.containsCredentials(question) else {
            return "Ask your question without including passwords, keys or codes."
        }
        if online, let gateway = AssistantGateway.shared {
            do {
                let answer = try await gateway.reply(
                    to: question, instructions: Self.instructions,
                    previous: context?.question == previous ? context : nil)
                try Task.checkCancellation()
                lastOnlineExchange = (question, answer)
                return answer
            } catch {
                guard !Task.isCancelled else { return "" }
                let fallback = await localReply(to: question, previous: previous)
                return "Online AI is unavailable. On-device help:\n\n" + fallback
            }
        }
        return await localReply(to: question, previous: previous)
    }

    private func localReply(to question: String, previous: String?) async -> String {
        let help = bestMatch(question)
        #if canImport(FoundationModels)
            if #available(iOS 26.0, *), Self.canGenerate {
                let instructions = Self.instructions + "\nExtra reference: \(help ?? "")"
                do {
                    let session = LanguageModelSession(instructions: instructions)
                    let prompt = previous.map { "Previous question: \($0)\nFollow-up: \(question)" } ?? question
                    let response = try await session.respond(to: prompt)
                    if !response.content.trimmed.isEmpty { return response.content }
                } catch {
                    if Task.isCancelled { return "" }
                }
            }
        #endif
        return help
            ?? "I can help with setup, expired codes, passwords, account recovery and privacy. Try asking “Why was my code rejected?” or contact Support from the side menu."
    }

    private func bestMatch(_ query: String) -> String? {
        let terms = Set(query.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init))
        var highest = 0.32
        var match: String?
        for topic in Self.topics {
            let hits = topic.keywords.intersection(terms).count
            let distance = embedding?.distance(between: query, and: topic.title) ?? 1
            let score = max(0, 1 - distance) + Double(hits) * 0.48
            if score > highest {
                highest = score
                match = topic.answer
            }
        }
        return match
    }

    private struct Topic {
        let title: String
        let keywords: Set<String>
        let answer: String
    }

    private static let topics: [Topic] = [
        Topic(
            title: "Why was my code rejected?",
            keywords: ["rejected", "invalid", "expired", "wrong", "incorrect", "time", "clock", "working", "sync"],
            answer:
                "Check that you chose the right account. Go to Settings → General → Date & Time and turn on Set Automatically. Wait for the next code, then tap the card and paste it right away. If it still fails, use a recovery code to check the service’s authenticator settings."
        ),
        Topic(
            title: "How do I add an account?",
            keywords: ["setup", "add", "enable", "manual", "start", "set", "configure", "key"],
            answer:
                "In your service’s security settings, enable two-step verification and choose an authenticator app. In CodeLatch, tap + and choose Scan QR code or Manual. Check the service and account name, save, then enter your first code back at the service. Keep its recovery codes separately."
        ),
        Topic(
            title: "How do I scan a QR code on this phone?",
            keywords: ["qr", "photo", "scan", "camera", "screenshot", "image", "scanning"],
            answer:
                "Tap Scan QR code and point the camera at the setup QR from your service. If the image is on this device, tap Choose from Photos. Use a single time-based account QR, not a link or account transfer QR. Treat the image like a password and remove unneeded copies."
        ),
        Topic(
            title: "How do I move to a new phone or recover a lost account?",
            keywords: [
                "backup", "restore", "reset", "lost", "transfer", "move", "new", "recovery", "recover", "locked",
            ],
            answer:
                "Keys do not move to a new device. While you have access, sign in to each service and enroll the new authenticator in its security settings. Verify a code before removing the old account. If you lost access, use a recovery code or the service’s official recovery process."
        ),
        Topic(
            title: "How do I create a strong password?",
            keywords: ["password", "passwords", "generator", "length", "strong", "generate"],
            answer:
                "Open the side menu and tap Password generator. Choose at least 16 characters and keep several character groups on. Use a unique password for each account and store it in a trusted password manager before closing the generator. CodeLatch does not save it."
        ),
        Topic(
            title: "How do I copy a verification code?",
            keywords: ["copy", "paste", "clipboard", "tap", "refresh"],
            answer:
                "Tap the account card to copy its current code without spaces. The circle shows the seconds left. If only a few seconds remain, wait for a new code. The clipboard entry expires when the code refreshes."
        ),
        Topic(
            title: "How do I remove an account?",
            keywords: ["delete", "remove", "disable", "off"],
            answer:
                "First confirm you have another way to sign in. To stop using 2FA, change it at the service itself. Then tap the three dots on the CodeLatch account card, choose Remove account and confirm. Removing a key here does not disable 2FA at the service."
        ),
        Topic(
            title: "What is two-factor authentication and why does it work offline?",
            keywords: ["2fa", "totp", "authentication", "offline", "privacy", "stored", "keychain", "internet"],
            answer:
                "Two-factor authentication adds a second sign-in check after your password. CodeLatch uses your setup key and the device clock to create a short-lived code, even offline. The setup key stays in this device’s Keychain. Never share it or a sign-in code with anyone."
        ),
        Topic(
            title: "How can I avoid a phishing scam?",
            keywords: ["share", "phishing", "scam", "stolen", "hacked", "compromised", "safe"],
            answer:
                "Do not send anyone your sign-in code or setup key. Open the service’s app or type its known address yourself. If you already shared a code, change your password, revoke unfamiliar sessions and check your recovery settings. Replace the authenticator setup if its secret was exposed."
        ),
    ]
}
