import Foundation

enum AppSettings {

    private static let autoplaySoundKey = "autoplaySound"
    private static let savedArtworkIDsKey = "savedArtworkIDs"

    static func isArtworkSaved(_ id: String) -> Bool {
        UserDefaults.standard.stringArray(forKey: savedArtworkIDsKey)?.contains(id) ?? false
    }

    static func markArtworkSaved(_ id: String) {
        var ids = Set(UserDefaults.standard.stringArray(forKey: savedArtworkIDsKey) ?? [])
        ids.insert(id)
        UserDefaults.standard.set(ids.sorted(), forKey: savedArtworkIDsKey)
    }

    /// Start every artwork video with sound on instead of muted.
    static var autoplaySound: Bool {
        get { UserDefaults.standard.bool(forKey: autoplaySoundKey) }
        set { UserDefaults.standard.set(newValue, forKey: autoplaySoundKey) }
    }

    static let productionURL = URL(string: "https://helenagrinshpun.art")!

    /// Debug builds use the dev site. Release builds, including TestFlight, use production,
    /// so testers and App Review see the same content as App Store users.
    static var websiteURL: URL {
        #if DEBUG
        return URL(string: "https://dev.helenagrinshpun.art")!
        #else
        return productionURL
        #endif
    }

    static let instagramURL = URL(string: "https://www.instagram.com/helena_grinshpun/")!
}
