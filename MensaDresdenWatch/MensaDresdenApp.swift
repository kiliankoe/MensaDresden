//
//  MensaDresdenApp.swift
//  MensaDresdenWatch
//
//  Created by Lars Westermann on 21.04.22.
//  Copyright © 2022 Kilian Koeltzsch. All rights reserved.
//

import SwiftUI

@main
struct MensaDresdenApp: App {
  private var settings: Settings
  private var locationManager: LocationManager
  private var api: API

  @Environment(\.scenePhase) private var scenePhase

  init() {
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

    Analytics.setup()

    Analytics.send(
      .currentSettings,
      with: [
        "settingsFavoritedCanteensCount": String(self.settings.favoriteCanteens.count),
        "settingsHasAutoloadCredentials": String(self.settings.autoloadCardnumber != nil),
        "settingsCanteenSortingMode": self.settings.canteenSorting.rawValue,
        "settingsUserDiet": self.settings.userDiet.rawValue,
        "settingsPriceType": self.settings.priceType.rawValue,
        "settingsHasChangedIngredientList": String(
          UserDefaults.mensaDresdenGroup.object(forKey: "ingredientBlacklist") != nil),
        "settingsHasChangedAllergenList": String(
          UserDefaults.mensaDresdenGroup.object(forKey: "allergenBlacklist") != nil),
      ])
  }

  var body: some Scene {
    WindowGroup {
      AppView()
        .environment(settings)
        .environment(locationManager)
        .environment(api)
    }
    .onChange(of: scenePhase) { _, phase in
      // They may be old by now, or an earlier load may have failed, e.g. while offline.
      guard phase == .active else { return }
      Task { await api.loadCanteens() }
    }
  }
}
