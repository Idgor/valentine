import Foundation

struct AppStoreLink {
    let product: URL

    var review: URL {
        product.appending(queryItems: [URLQueryItem(name: "action", value: "write-review")])
    }

    init?(id: String) {
        guard let url = URL(string: "https://apps.apple.com/app/id\(id)") else { return nil }
        product = url
    }
}
