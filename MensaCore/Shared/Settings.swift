import EmealKit
import Foundation
import KeychainAccess
import KeychainItem
import Observation
import os.log

/// User settings, stored in the app group so the widgets can read them.
/// Only the apps create it: `init` migrates the app's own standard defaults and keychain items, so the widgets read
/// the stored values directly instead.
@Observable
class Settings {
  @ObservationIgnored let keychain = Keychain.autoload
  @ObservationIgnored private let defaults = UserDefaults.mensaDresdenGroup

  init() {
    Self.migrateSettingsToAppGroup()
    Self.migrateBlocklistsToAppGroup()
    Self.migrateAutoloadCredentials(to: keychain)
    Self.migrateAutoloadCredentialsToAppGroup(keychain)

    // Assigning in init skips `didSet`, so nothing is written back.
    favoriteCanteens = defaults.stringArray(forKey: "favoriteCanteens") ?? []
    priceType = defaults.string(forKey: "priceType").flatMap(PriceType.init(rawValue:)) ?? .student
    canteenSorting =
      defaults.string(forKey: "canteenSorting").flatMap(CanteenSorting.init(rawValue:)) ?? .default
    let preferences = MealPreferences(defaults: defaults)
    userDiet = preferences.diet
    ingredientBlacklist = preferences.unwantedIngredients
    allergenBlacklist = preferences.unwantedAllergens
    translateMeals = defaults.object(forKey: "translateMeals") as? Bool ?? true
    appDataMode =
      defaults.string(forKey: "appDataMode").flatMap(AppDataMode.init(rawValue:)) ?? .live
    autoloadCardnumber = keychain.autoloadCardnumber
    autoloadPassword = keychain.autoloadPassword
  }

  // MARK: Migrations

  private static func migrateSettingsToAppGroup() {
    let migratedKey = "appSettingsMigratedToAppGroup"
    defer { UserDefaults.standard.setValue(true, forKey: migratedKey) }
    guard !UserDefaults.standard.bool(forKey: migratedKey) else { return }

    UserDefaults.standard.moveValues(
      forKeys: [
        "favoriteCanteens",
        "priceType",
        "canteenSorting",
        "userDiet",
      ], to: .mensaDresdenGroup)
  }

  // Older versions kept writing the blocklists to the standard defaults after the migration above, so the
  // standard defaults hold their current values.
  private static func migrateBlocklistsToAppGroup() {
    let migratedKey = "blocklistsMigratedToAppGroup"
    defer { UserDefaults.standard.setValue(true, forKey: migratedKey) }
    guard !UserDefaults.standard.bool(forKey: migratedKey) else { return }

    UserDefaults.standard.moveValues(
      forKeys: ["ingredientBlacklist", "allergenBlacklist"], to: .mensaDresdenGroup)
  }

  // Credentials used to be stored with KeychainItem, which behaved weirdly.
  private static func migrateAutoloadCredentials(to keychain: Keychain) {
    let migratedKey = "autoloadCredentialsMigratedFromKeychainItem"
    defer { UserDefaults.standard.setValue(true, forKey: migratedKey) }
    guard !UserDefaults.standard.bool(forKey: migratedKey) else { return }

    @KeychainItem(account: "stuwedd.autoload.cardnumber") var legacyCardnumber: String?
    @KeychainItem(account: "stuwedd.autoload.password") var legacyPassword: String?
    if let legacyCardnumber {
      keychain.autoloadCardnumber = legacyCardnumber
    }
    if let legacyPassword {
      keychain.autoloadPassword = legacyPassword
    }
  }

  // Credentials used to be stored in the app's default keychain access group, which the widgets can't read.
  private static func migrateAutoloadCredentialsToAppGroup(_ keychain: Keychain) {
    let migratedKey = "autoloadCredentialsMigratedToAppGroup"
    guard !UserDefaults.standard.bool(forKey: migratedKey) else { return }

    // Without an access group, KeychainAccess searches all of the app's access groups.
    let anyGroupKeychain = Keychain(service: "io.kilian.mensadresden")
    do {
      for key in ["autoloadCardnumber", "autoloadPassword"] {
        // Throws instead of returning nil while the keychain is locked, so the migration is retried later.
        let item = try anyGroupKeychain.get(key) { attributes in
          attributes.flatMap { attributes in
            attributes.data.map { (data: $0, accessGroup: attributes.accessGroup) }
          }
        }
        guard let item, item.accessGroup != keychain.accessGroup else { continue }
        // Copy before deleting so an interruption can't lose the credentials.
        try keychain.set(item.data, key: key)
        if let accessGroup = item.accessGroup {
          try Keychain(service: "io.kilian.mensadresden", accessGroup: accessGroup).remove(key)
        }
      }
      UserDefaults.standard.setValue(true, forKey: migratedKey)
      Logger.settings.info("Migrated autoload credentials to app group keychain")
    } catch {
      Logger.settings.error("Failed migrating autoload credentials: \(String(describing: error))")
    }
  }

  // MARK: Favorites

  var favoriteCanteens: [String] {
    didSet { defaults.set(favoriteCanteens, forKey: "favoriteCanteens") }
  }

  func toggleFavorite(canteen: String) {
    if let idx = favoriteCanteens.firstIndex(of: canteen) {
      favoriteCanteens.remove(at: idx)
    } else {
      favoriteCanteens.append(canteen)
    }
  }

  // MARK: Price Type

  enum PriceType: String, CaseIterable {
    case student
    case employee
  }

  var priceType: PriceType {
    didSet { defaults.set(priceType.rawValue, forKey: "priceType") }
  }

  // MARK: Canteen Sorting

  enum CanteenSorting: String, CaseIterable {
    case `default`
    case distance
    case alphabetical
  }

  var canteenSorting: CanteenSorting {
    didSet {
      defaults.set(canteenSorting.rawValue, forKey: "canteenSorting")
      if canteenSorting == .distance {
        LocationManager.shared.start()
      } else {
        LocationManager.shared.stop()
      }
    }
  }

  // MARK: Ingredients & Allergens

  var userDiet: DietType {
    didSet { defaults.set(userDiet.rawValue, forKey: "userDiet") }
  }

  var ingredientBlacklist: [Ingredient] {
    didSet { defaults.set(ingredientBlacklist.map(\.rawValue), forKey: "ingredientBlacklist") }
  }

  var allergenBlacklist: [Allergen] {
    didSet { defaults.set(allergenBlacklist.map(\.rawValue), forKey: "allergenBlacklist") }
  }

  var mealPreferences: MealPreferences {
    MealPreferences(
      diet: userDiet, unwantedIngredients: ingredientBlacklist, unwantedAllergens: allergenBlacklist
    )
  }

  // MARK: Translation

  var translateMeals: Bool {
    didSet { defaults.set(translateMeals, forKey: "translateMeals") }
  }

  // MARK: Data Source

  var appDataMode: AppDataMode {
    didSet { defaults.set(appDataMode.rawValue, forKey: "appDataMode") }
  }

  var useFixtureData: Bool {
    get {
      appDataMode == .fixtures
    }
    set {
      appDataMode = newValue ? .fixtures : .live
    }
  }

  // MARK: Autoload

  // Writing nil deletes the item, which `resetAll()` relies on.
  var autoloadCardnumber: String? {
    didSet { keychain.autoloadCardnumber = autoloadCardnumber }
  }
  var autoloadPassword: String? {
    didSet { keychain.autoloadPassword = autoloadPassword }
  }

  var areAutoloadCredentialsAvailable: Bool {
    switch (autoloadCardnumber, autoloadPassword) {
    case (nil, _), (_, nil):
      return false
    case ("", _), (_, ""):
      return false
    default:
      return true
    }
  }

  func resetAll() {
    self.favoriteCanteens = []
    self.priceType = .student
    self.canteenSorting = .default
    self.userDiet = .all
    self.ingredientBlacklist = []
    self.allergenBlacklist = []
    self.translateMeals = true
    self.appDataMode = .live
    self.autoloadCardnumber = nil
    self.autoloadPassword = nil
  }
}
