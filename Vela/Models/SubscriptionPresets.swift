import Foundation

struct SubscriptionPreset: Identifiable, Sendable {
    let id: String
    let name: String
    let shortName: String
    let sfSymbol: String
    let currency: BillCurrency
    let vndAmount: Int64
    let usdAmount: Double?
    let cycle: BillCycle
    let sharedMembers: Int
    let keywords: [String]
    let suggestedCategoryName: String
    let managementURL: String
}

enum SubscriptionPresets {
    static let all: [SubscriptionPreset] = [
        SubscriptionPreset(
            id: "claude-pro",
            name: "Claude Pro",
            shortName: "Claude Pro",
            sfSymbol: "cpu",
            currency: .usd,
            vndAmount: 525_300,
            usdAmount: 20,
            cycle: .monthly,
            sharedMembers: 1,
            keywords: ["claude", "anthropic"],
            suggestedCategoryName: "Hóa đơn & Nhà cửa",
            managementURL: "https://claude.ai/settings/billing"
        ),
        SubscriptionPreset(
            id: "claude-max",
            name: "Claude Max",
            shortName: "Claude Max",
            sfSymbol: "cpu",
            currency: .usd,
            vndAmount: 2_626_500,
            usdAmount: 100,
            cycle: .monthly,
            sharedMembers: 1,
            keywords: ["claude", "anthropic"],
            suggestedCategoryName: "Hóa đơn & Nhà cửa",
            managementURL: "https://claude.ai/settings/billing"
        ),
        SubscriptionPreset(
            id: "chatgpt-plus",
            name: "ChatGPT Plus",
            shortName: "ChatGPT",
            sfSymbol: "bubble.left.and.text.bubble.right",
            currency: .usd,
            vndAmount: 525_300,
            usdAmount: 20,
            cycle: .monthly,
            sharedMembers: 1,
            keywords: ["chatgpt", "openai"],
            suggestedCategoryName: "Hóa đơn & Nhà cửa",
            managementURL: "https://chatgpt.com/#settings/Subscription"
        ),
        SubscriptionPreset(
            id: "cursor-pro",
            name: "Cursor Pro",
            shortName: "Cursor",
            sfSymbol: "chevron.left.forwardslash.chevron.right",
            currency: .usd,
            vndAmount: 525_300,
            usdAmount: 20,
            cycle: .monthly,
            sharedMembers: 1,
            keywords: ["cursor"],
            suggestedCategoryName: "Hóa đơn & Nhà cửa",
            managementURL: "https://www.cursor.com/settings"
        ),
        SubscriptionPreset(
            id: "youtube-premium",
            name: "YouTube Premium",
            shortName: "YouTube",
            sfSymbol: "play.rectangle",
            currency: .vnd,
            vndAmount: 79_000,
            usdAmount: nil,
            cycle: .monthly,
            sharedMembers: 1,
            keywords: ["youtube", "yt premium"],
            suggestedCategoryName: "Giải trí",
            managementURL: "https://www.youtube.com/paid_memberships"
        ),
        SubscriptionPreset(
            id: "youtube-family",
            name: "YouTube Family",
            shortName: "YT Family",
            sfSymbol: "play.rectangle.on.rectangle",
            currency: .vnd,
            vndAmount: 149_000,
            usdAmount: nil,
            cycle: .monthly,
            sharedMembers: 5,
            keywords: ["youtube", "yt family"],
            suggestedCategoryName: "Giải trí",
            managementURL: "https://www.youtube.com/paid_memberships"
        ),
        SubscriptionPreset(
            id: "icloud-200",
            name: "iCloud+ 200GB",
            shortName: "iCloud+",
            sfSymbol: "icloud",
            currency: .vnd,
            vndAmount: 59_000,
            usdAmount: nil,
            cycle: .monthly,
            sharedMembers: 1,
            keywords: ["icloud", "apple.com/bill"],
            suggestedCategoryName: "Giải trí",
            managementURL: "https://apps.apple.com/account/subscriptions"
        ),
        SubscriptionPreset(
            id: "spotify",
            name: "Spotify",
            shortName: "Spotify",
            sfSymbol: "music.note",
            currency: .vnd,
            vndAmount: 59_000,
            usdAmount: nil,
            cycle: .monthly,
            sharedMembers: 1,
            keywords: ["spotify"],
            suggestedCategoryName: "Giải trí",
            managementURL: "https://www.spotify.com/account/subscription/"
        ),
        SubscriptionPreset(
            id: "netflix",
            name: "Netflix",
            shortName: "Netflix",
            sfSymbol: "tv",
            currency: .vnd,
            vndAmount: 260_000,
            usdAmount: nil,
            cycle: .monthly,
            sharedMembers: 1,
            keywords: ["netflix"],
            suggestedCategoryName: "Giải trí",
            managementURL: "https://www.netflix.com/youraccount"
        ),
        SubscriptionPreset(
            id: "google-one-200",
            name: "Google One 200GB",
            shortName: "Google One",
            sfSymbol: "externaldrive",
            currency: .vnd,
            vndAmount: 69_000,
            usdAmount: nil,
            cycle: .monthly,
            sharedMembers: 1,
            keywords: ["google one", "google storage"],
            suggestedCategoryName: "Giải trí",
            managementURL: "https://one.google.com/settings"
        )
    ]
}
