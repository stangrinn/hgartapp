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

    /// Production site only for App Store builds; debug and TestFlight builds point to the dev site.
    static var websiteURL: URL {
        URL(string: isAppStoreBuild ? "https://helenagrinshpun.art" : "https://dev.helenagrinshpun.art")!
    }

    static let instagramURL = URL(string: "https://www.instagram.com/helena_grinshpun/")!

    private static var isAppStoreBuild: Bool {
        #if DEBUG
        return false
        #else
        return Bundle.main.appStoreReceiptURL?.lastPathComponent == "receipt"
        #endif
    }
}
