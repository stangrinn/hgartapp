import Foundation

enum AppSettings {

    private static let autoplaySoundKey = "autoplaySound"

    /// Start every artwork video with sound on instead of muted.
    static var autoplaySound: Bool {
        get { UserDefaults.standard.bool(forKey: autoplaySoundKey) }
        set { UserDefaults.standard.set(newValue, forKey: autoplaySoundKey) }
    }

    /// Production site only for App Store builds; debug and TestFlight builds point to the dev site.
    static var websiteURL: URL {
        URL(string: isAppStoreBuild ? "https://helenagrinshpun.art" : "https://dev.helenagrinshpun.art")!
    }

    private static var isAppStoreBuild: Bool {
        #if DEBUG
        return false
        #else
        return Bundle.main.appStoreReceiptURL?.lastPathComponent == "receipt"
        #endif
    }
}
