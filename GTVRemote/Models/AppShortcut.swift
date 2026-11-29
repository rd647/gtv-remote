import Foundation

struct AppShortcut: Identifiable, Hashable {
    let id: String
    let name: String
    let symbol: String
    let link: String

    static let common: [AppShortcut] = [
        AppShortcut(id: "youtube", name: "YouTube", symbol: "play.rectangle.fill",
                    link: "https://www.youtube.com"),
        AppShortcut(id: "netflix", name: "Netflix", symbol: "n.circle.fill",
                    link: "https://www.netflix.com/title"),
        AppShortcut(id: "prime", name: "Prime Video", symbol: "p.circle.fill",
                    link: "https://www.amazon.com/gp/video/storefront"),
        AppShortcut(id: "disney", name: "Disney+", symbol: "d.circle.fill",
                    link: "https://www.disneyplus.com"),
        AppShortcut(id: "appletv", name: "Apple TV", symbol: "tv.fill",
                    link: "https://tv.apple.com")
    ]
}
