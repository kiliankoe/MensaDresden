import Foundation
import TelemetryDeck

enum Analytics: String {
  case currentSettings

  // API
  case apiFailedCanteenLoading
  case apiFailedMealLoading
  case apiFailedAutoloadTransactionsLoading

  static func send(_ signal: Analytics, with: [String: String] = [:]) {
    // Not set up while the app only runs an intent in the background.
    guard TelemetryManager.isInitialized else { return }
    TelemetryDeck.signal(signal.rawValue, parameters: with)
  }

  static func setup() {
    TelemetryDeck.initialize(config: .init(appID: "3EA0AAB8-D7B0-405B-9AE7-DF686B8009FE"))
  }
}
