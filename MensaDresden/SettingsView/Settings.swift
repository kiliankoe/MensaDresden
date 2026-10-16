import Foundation
import SwiftUI
import Combine
import KeychainItem
import EmealKit
import os.log
import KeychainAccess

class Settings: ObservableObject {
    let keychain = Keychain.autoload

    init() {
        Self.migrateSettingsToAppGroup()
        Self.migrateBlocklistsToAppGroup()

        $autoloadCardnumber
            .debounce(for: .seconds(1), scheduler: DispatchQueue.main)
            .sink { [weak self] newValue in
                if let newValue {
                    self?.keychain.autoloadCardnumber = newValue
                }
            }
            .store(in: &cancelSet)

        $autoloadPassword
            .debounce(for: .seconds(1), scheduler: DispatchQueue.main)
            .sink { [weak self] newValue in
                if let newValue {
                    self?.keychain.autoloadPassword = newValue
                }
            }
            .store(in: &cancelSet)

        migrateAutoloadCredentials()
        migrateAutoloadCredentialsToAppGroup()

        // Initialize UI with values from keychain
        if let cardnumber = keychain.autoloadCardnumber {
            self.autoloadCardnumber = cardnumber
        }
        if let password = keychain.autoloadPassword {
            self.autoloadPassword = password
        }
    }

    private var cancelSet: Set<AnyCancellable> = []

    // MARK: Migrations

    private static func migrateSettingsToAppGroup() {
        let migratedKey = "appSettingsMigratedToAppGroup"
        defer { UserDefaults.standard.setValue(true, forKey: migratedKey) }
        guard !UserDefaults.standard.bool(forKey: migratedKey) else { return }

        UserDefaults.standard.moveValues(forKeys: [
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

        UserDefaults.standard.moveValues(forKeys: ["ingredientBlacklist", "allergenBlacklist"], to: .mensaDresdenGroup)
    }

    // Potentially migrate old credentials from old keychain wrapper
    private func migrateAutoloadCredentials() {
        let migratedKey = "autoloadCredentialsMigratedFromKeychainItem"
        defer { UserDefaults.standard.setValue(true, forKey: migratedKey) }
        guard !UserDefaults.standard.bool(forKey: migratedKey) else { return }

        if let cardnumber = legacyAutoloadCardnumber {
            self.keychain.autoloadCardnumber = cardnumber
        }
        if let password = legacyAutoloadPassword {
            self.keychain.autoloadPassword = password
        }
    }

    // Credentials used to be stored in the app's default keychain access group, which the widgets can't read.
    private func migrateAutoloadCredentialsToAppGroup() {
        let migratedKey = "autoloadCredentialsMigratedToAppGroup"
        guard !UserDefaults.standard.bool(forKey: migratedKey) else { return }

        // Without an access group, KeychainAccess searches all of the app's access groups.
        let anyGroupKeychain = Keychain(service: "io.kilian.mensadresden")
        do {
            for key in ["autoloadCardnumber", "autoloadPassword"] {
                // Throws instead of returning nil while the keychain is locked, so the migration is retried later.
                let item = try anyGroupKeychain.get(key) { attributes in
                    attributes.flatMap { attributes in attributes.data.map { (data: $0, accessGroup: attributes.accessGroup) } }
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

    @UserDefault("favoriteCanteens", defaultValue: [], suite: .mensaDresdenGroup)
    var favoriteCanteens: [String] {
        didSet {
            self.objectWillChange.send()
        }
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

    @UserDefault("priceType", defaultValue: PriceType.student.rawValue)
    var priceType: PriceType.RawValue
    var priceTypeBinding: Binding<PriceType> {
        return Binding<PriceType>(
            get: {
                PriceType(rawValue: self.priceType)!
            },
            set: { val in
                self.priceType = val.rawValue
                self.objectWillChange.send()
            })
    }
    var priceTypeIsStudent: Bool {
        priceType == PriceType.student.rawValue
    }

    // MARK: Canteen Sorting

    enum CanteenSorting: String, CaseIterable {
        case `default`
        case distance
        case alphabetical
    }

    @UserDefault("canteenSorting", defaultValue: CanteenSorting.default.rawValue)
    var canteenSorting: CanteenSorting.RawValue
    var canteenSortingBinding: Binding<CanteenSorting> {
        return Binding<CanteenSorting>(
        get: {
            CanteenSorting(rawValue: self.canteenSorting) ?? .default
        },
        set: { val in
            if val == .distance {
                LocationManager.shared.start()
            } else {
                LocationManager.shared.stop()
            }
            self.canteenSorting = val.rawValue
            self.objectWillChange.send()
        })
    }

    // MARK: Ingredients & Allergens

    @UserDefault("userDiet", defaultValue: DietType.all.rawValue)
    var userDiet: DietType.RawValue
    var userDietBinding: Binding<String> {
        Binding<String>(
            get: {
                self.userDiet
            },
            set: {
                self.userDiet = $0
                self.objectWillChange.send()
            }
        )
    }


    var ingredientBlacklist = BlacklistBinding<Ingredient>(userDefaultsKey: "ingredientBlacklist") {
        didSet {
            self.objectWillChange.send()
        }
    }

    var allergenBlacklist = BlacklistBinding<Allergen>(userDefaultsKey: "allergenBlacklist") {
        didSet {
            self.objectWillChange.send()
        }
    }

    var mealPreferences: MealPreferences {
        MealPreferences(defaults: .mensaDresdenGroup)
    }

    // MARK: Translation

    @UserDefault("translateMeals", defaultValue: true)
    var translateMeals: Bool {
        didSet {
            self.objectWillChange.send()
        }
    }

    // MARK: Data Source

    @UserDefault("appDataMode", defaultValue: AppDataMode.live.rawValue)
    private var appDataModeRawValue: String

    var appDataMode: AppDataMode {
        get {
            AppDataMode(rawValue: appDataModeRawValue) ?? .live
        }
        set {
            appDataModeRawValue = newValue.rawValue
            self.objectWillChange.send()
        }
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

    // These two are no longer used (KeychainItem behaves weirdly). They're sticking around to possibly be migrated
    // using `migrateAutoloadCredentials()` above and will be removed at some point in the future.
    @KeychainItem(account: "stuwedd.autoload.cardnumber")
    private var legacyAutoloadCardnumber: String?
    @KeychainItem(account: "stuwedd.autoload.password")
    private var legacyAutoloadPassword: String?

    @Published var autoloadCardnumber: String?
    @Published var autoloadPassword: String?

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
        self.priceType = PriceType.student.rawValue
        self.canteenSorting = CanteenSorting.default.rawValue
        self.userDiet = DietType.all.rawValue
        self.ingredientBlacklist.reset()
        self.allergenBlacklist.reset()
        self.translateMeals = true
        self.appDataMode = .live
        self.autoloadCardnumber = nil
        self.autoloadPassword = nil
    }
}
