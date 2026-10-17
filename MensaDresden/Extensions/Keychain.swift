import KeychainAccess

nonisolated extension Keychain {
  /// Stored in the app group so the widgets can fetch Autoload transactions.
  /// Computed because `Keychain` isn't Sendable. An instance only holds its configuration.
  static var autoload: Keychain {
    Keychain(service: "io.kilian.mensadresden", accessGroup: "group.io.kilian.MensaDresden")
  }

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
