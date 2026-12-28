import Foundation

/// The conversation's Nuance session token in a grant from the app server (CallGrant.token). The app only follows
/// that conversation with it; the server holds the Nuance key and creates the conversation.
struct SessionTicket: Decodable {
    let token: String

    func validated() throws -> String {
        guard token.hasPrefix("st_"), token.count > 3 else { throw Issue.configuration }
        return token
    }
}
