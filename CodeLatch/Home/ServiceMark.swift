import SwiftUI

struct ServiceMark: View {
    let service: String

    var body: some View {
        let tile = RoundedRectangle(cornerRadius: 13)
        ZStack {
            if let icon {
                tile.fill(.white)
                tile.strokeBorder(Palette.line, lineWidth: 1)
                Image(icon)
                    .resizable()
                    .scaledToFit()
                    .padding(7)
            } else {
                tile.fill(color.opacity(0.13))
                Text(service.prefix(1).uppercased())
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(color)
            }
        }
        .frame(width: 44, height: 44)
        .accessibilityHidden(true)
    }

    private var color: Color {
        let palette = [Palette.accent, Color.indigo, .purple, Palette.success, .orange, .cyan, .pink]
        let index = service.lowercased().utf8.reduce(0) { ($0 + Int($1)) % palette.count }
        return palette[index]
    }

    private var icon: ImageResource? {
        var key = service.trimmed.lowercased()
        if key.contains(".") {
            let address = key.contains("://") ? key : "https://" + key
            guard let url = URLComponents(string: address),
                url.scheme == "https" || url.scheme == "http",
                url.user == nil, let host = url.host, host.contains(".")
            else { return nil }
            key = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        }

        return switch key {
        case "amazon", "амазон", "amazon.com", "amazon.co.uk", "amazon.de", "amazon.ca", "amazon.fr", "amazon.it",
            "amazon.es", "amazon.in", "amazon.co.jp", "amazon.com.au", "amazon.com.br", "amazon.com.mx":
            .serviceAmazon
        case "apple", "apple id", "apple account", "apple.com", "icloud", "icloud.com": .serviceApple
        case "aws", "amazon web services", "aws.amazon.com", "signin.aws.amazon.com": .serviceAWS
        case "bitwarden", "bitwarden.com", "vault.bitwarden.com": .serviceBitwarden
        case "cloudflare", "cloudflare.com", "dash.cloudflare.com": .serviceCloudflare
        case "discord", "discord.com", "discordapp.com": .serviceDiscord
        case "dropbox", "dropbox.com": .serviceDropbox
        case "facebook", "facebook.com", "fb", "fb.com": .serviceFacebook
        case "github", "github.com": .serviceGitHub
        case "gitlab", "gitlab.com": .serviceGitLab
        case "google", "google.com", "accounts.google.com", "gmail", "gmail.com", "google workspace": .serviceGoogle
        case "instagram", "instagram.com": .serviceInstagram
        case "linkedin", "linkedin.com": .serviceLinkedIn
        case "microsoft", "microsoft.com", "microsoft 365", "office 365", "outlook", "outlook.com", "live.com":
            .serviceMicrosoft
        case "notion", "notion.so", "notion.com": .serviceNotion
        case "openai", "openai.com", "chatgpt", "chatgpt.com", "chat.openai.com": .serviceOpenAI
        case "paypal", "paypal.com": .servicePayPal
        case "proton", "proton.me", "protonmail", "proton mail", "protonmail.com": .serviceProtonMail
        case "reddit", "реддит", "reddit.com", "old.reddit.com", "new.reddit.com": .serviceReddit
        case "slack", "slack.com": .serviceSlack
        case "steam", "steampowered.com", "store.steampowered.com", "steamcommunity.com": .serviceSteam
        case "telegram", "телеграм", "telegram.org", "t.me": .serviceTelegram
        case "tiktok", "tiktok.com": .serviceTikTok
        case "twitch", "twitch.tv": .serviceTwitch
        case "wordpress", "wordpress.org", "wordpress.com": .serviceWordPress
        case "x", "x.com", "twitter", "twitter.com", "x (twitter)": .serviceX
        case "yandex", "яндекс", "yandex.ru", "yandex.com", "ya.ru": .serviceYandex
        default: nil
        }
    }
}
