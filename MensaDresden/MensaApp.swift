import SwiftUI
import WidgetKit

@main
struct MensaApp: App {
  private var settings: Settings
  private var locationManager: LocationManager
  private var api: API
  private var feedparser: Feedparser

  @Environment(\.scenePhase) private var scenePhase
  @State private var hasSentSettings = false
  @State private var launchNotice: LaunchNotice?

  init() {
    _launchNotice = State(initialValue: LaunchNotice.atLaunch())
    self.settings = Settings()

    if CommandLine.arguments.contains("--uitesting") {
      self.settings.resetAll()
    }

    // Prefill settings from environment (for testing and screenshots)
    if let preFavorited = ProcessInfo.processInfo.environment["favoriteCanteens"] {
      let canteens = preFavorited.split(separator: ",").map(String.init)
      self.settings.favoriteCanteens = canteens
    }

    if let autoloadUsername = ProcessInfo.processInfo.environment["autoloadUsername"] {
      self.settings.autoloadCardnumber = autoloadUsername
    }
    if let autoloadPassword = ProcessInfo.processInfo.environment["autoloadPassword"] {
      self.settings.autoloadPassword = autoloadPassword
    }

    if let currentBalanceStr = ProcessInfo.processInfo.environment["emeal.currentbalance"] {
      let currentBalance = Double(currentBalanceStr) ?? 0.0
      UserDefaults.mensaDresdenGroup.set(currentBalance, forKey: "emeal.currentbalance")
    }
    if let lastTransactionStr = ProcessInfo.processInfo.environment["emeal.lasttransaction"] {
      let lastTransaction = Double(lastTransactionStr) ?? 0.0
      UserDefaults.mensaDresdenGroup.set(lastTransaction, forKey: "emeal.lasttransaction")
    }
    if let lastScanStr = ProcessInfo.processInfo.environment["emeal.lastscan"] {
      let lastScan = Double(lastScanStr).flatMap { Date(timeIntervalSince1970: $0) } ?? Date()
      UserDefaults.mensaDresdenGroup.set(lastScan, forKey: "emeal.lastscan")
    }

    if settings.canteenSorting == .distance {
      LocationManager.shared.start()
    }

    self.locationManager = LocationManager.shared
    self.api = API(settings: self.settings)
    self.feedparser = Feedparser()

    Analytics.setup()
  }

  /// Sent once the app shows, since Shortcuts also launch it in the background to run an intent.
  private func sendCurrentSettings() {
    Analytics.send(
      .currentSettings,
      with: [
        "settingsFavoritedCanteensCount": String(settings.favoriteCanteens.count),
        "settingsHasAutoloadCredentials": String(settings.autoloadCardnumber != nil),
        "settingsCanteenSortingMode": settings.canteenSorting.rawValue,
        "settingsUserDiet": settings.userDiet.rawValue,
        "settingsPriceType": settings.priceType.rawValue,
        "settingsHasChangedIngredientList": String(
          UserDefaults.mensaDresdenGroup.object(forKey: "ingredientBlacklist") != nil),
        "settingsHasChangedAllergenList": String(
          UserDefaults.mensaDresdenGroup.object(forKey: "allergenBlacklist") != nil),
      ])
  }

  var body: some Scene {
    WindowGroup {
      AppView(launchNotice: $launchNotice)
        .environment(settings)
        .environment(locationManager)
        .environment(api)
        .environment(feedparser)
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active, !hasSentSettings {
        hasSentSettings = true
        sendCurrentSettings()
      }
      // Settings, favorites and scans all change while the app is open, so one reload covers them.
      if phase == .background {
        WidgetCenter.shared.reloadAllTimelines()
      }
    }
  }
}
