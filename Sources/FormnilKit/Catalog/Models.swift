public enum ModelFamily: String, Sendable {
    case pro = "https://support.apple.com/en-us/108052"
    case air = "https://support.apple.com/en-us/102869"
    case studio = "https://support.apple.com/en-us/102231"
    case neo = "https://everymac.com/systems/apple/macbook-neo/specs/macbook-neo-a18-pro-6-core-cpu-5-core-gpu-13-2026-specs.html"
}

public struct ModelIdentity: Sendable {
    public let name: String
    public let family: ModelFamily

    init(_ name: String, _ family: ModelFamily) {
        self.name = name
        self.family = family
    }
}

extension HardwareCatalog {
    // A marketing name carries no component count, sensor or layout information.
    public static let models: [String: ModelIdentity] = [
        "MacBookAir6,1": ModelIdentity("MacBook Air 11″", .air),
        "MacBookPro11,3": ModelIdentity("MacBook Pro 15″", .pro),
        "MacBookPro14,3": ModelIdentity("MacBook Pro 15″", .pro),
        "Mac17,3": ModelIdentity("MacBook Air 13″", .air),
        "Mac17,4": ModelIdentity("MacBook Air 15″", .air),
        "Mac17,5": ModelIdentity("MacBook Neo", .neo),
        "Mac17,11": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac17,13": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac17,7": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac17,9": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac18,1": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac17,10": ModelIdentity("MacBook Pro 16″", .pro),
        "Mac17,12": ModelIdentity("MacBook Pro 16″", .pro),
        "Mac17,6": ModelIdentity("MacBook Pro 16″", .pro),
        "Mac17,8": ModelIdentity("MacBook Pro 16″", .pro),
        "Mac16,12": ModelIdentity("MacBook Air 13″", .air),
        "Mac16,13": ModelIdentity("MacBook Air 15″", .air),
        "Mac17,2": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac15,12": ModelIdentity("MacBook Air 13″", .air),
        "Mac15,13": ModelIdentity("MacBook Air 15″", .air),
        "Mac16,6": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac16,8": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac16,1": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac16,5": ModelIdentity("MacBook Pro 16″", .pro),
        "Mac16,7": ModelIdentity("MacBook Pro 16″", .pro),
        "Mac14,15": ModelIdentity("MacBook Air 15″", .air),
        "Mac14,5": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac14,9": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac15,6": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac15,8": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac15,10": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac15,3": ModelIdentity("MacBook Pro 14″", .pro),
        "Mac14,6": ModelIdentity("MacBook Pro 16″", .pro),
        "Mac14,10": ModelIdentity("MacBook Pro 16″", .pro),
        "Mac15,7": ModelIdentity("MacBook Pro 16″", .pro),
        "Mac15,9": ModelIdentity("MacBook Pro 16″", .pro),
        "Mac15,11": ModelIdentity("MacBook Pro 16″", .pro),
        "Mac14,2": ModelIdentity("MacBook Air", .air),
        "Mac14,7": ModelIdentity("MacBook Pro 13″", .pro),
        "MacBookPro18,3": ModelIdentity("MacBook Pro 14″", .pro),
        "MacBookPro18,4": ModelIdentity("MacBook Pro 14″", .pro),
        "MacBookPro18,1": ModelIdentity("MacBook Pro 16″", .pro),
        "MacBookPro18,2": ModelIdentity("MacBook Pro 16″", .pro),
        "MacBookAir10,1": ModelIdentity("MacBook Air", .air),
        "MacBookAir9,1": ModelIdentity("MacBook Air", .air),
        "MacBookPro16,2": ModelIdentity("MacBook Pro 13″", .pro),
        "MacBookPro16,3": ModelIdentity("MacBook Pro 13″", .pro),
        "MacBookPro17,1": ModelIdentity("MacBook Pro 13″", .pro),
        "MacBookAir8,2": ModelIdentity("MacBook Air", .air),
        "MacBookPro15,2": ModelIdentity("MacBook Pro 13″", .pro),
        "MacBookPro15,4": ModelIdentity("MacBook Pro 13″", .pro),
        "MacBookPro15,1": ModelIdentity("MacBook Pro 15″", .pro),
        "MacBookPro15,3": ModelIdentity("MacBook Pro 15″", .pro),
        "MacBookPro16,1": ModelIdentity("MacBook Pro 16″", .pro),
        "MacBookPro16,4": ModelIdentity("MacBook Pro 16″", .pro),
        "MacBookAir8,1": ModelIdentity("MacBook Air", .air),
        "Mac13,1": ModelIdentity("Mac Studio", .studio),
        "Mac13,2": ModelIdentity("Mac Studio", .studio),
        "Mac14,13": ModelIdentity("Mac Studio", .studio),
        "Mac14,14": ModelIdentity("Mac Studio", .studio),
        "Mac15,14": ModelIdentity("Mac Studio", .studio),
        "Mac16,9": ModelIdentity("Mac Studio", .studio),
        "Mac17,14": ModelIdentity("Mac Studio", .studio),
        "Mac17,15": ModelIdentity("Mac Studio", .studio),
    ]
}
