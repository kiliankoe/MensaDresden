import KeychainAccess

extension Keychain {
    /// Stored in the app group so the widgets can fetch Autoload transactions.
    static let autoload = Keychain(service: "io.kilian.mensadresden", accessGroup: "group.io.kilian.MensaDresden")

    var autoloadCardnumber: String? {
        get {
            self["autoloadCardnumber"]
        }
        set {
            self["autoloadCardnumber"] = newValue
        }
    }

    var autoloadPassword: String? {
        get {
            self["autoloadPassword"]
        }
        set {
            self["autoloadPassword"] = newValue
        }
    }
}
