import EmealKit
import Foundation
import Observation
import StoreKit

/// The last scanned balance, stored in the app group so the Emeal widget can show it.
@Observable
class ObservableEmeal: EmealDelegate {
  @ObservationIgnored private let defaults = UserDefaults.mensaDresdenGroup

  private(set) var currentBalance: Double {
    didSet { defaults.set(currentBalance, forKey: "emeal.currentbalance") }
  }

  private(set) var lastTransaction: Double {
    didSet { defaults.set(lastTransaction, forKey: "emeal.lasttransaction") }
  }

  private(set) var lastScanDate: Date? {
    didSet { defaults.set(lastScanDate, forKey: "emeal.lastscan") }
  }

  public func readData(currentBalance: Double, lastTransaction: Double) {
    self.currentBalance = currentBalance
    self.lastTransaction = lastTransaction
    self.lastScanDate = Date()

    DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
      if let scene = UIApplication.shared.connectedScenes.first(where: {
        $0.activationState == .foregroundActive
      }) as? UIWindowScene {
        SKStoreReviewController.requestReview(in: scene)
      }
    }
  }

  private(set) var error: Error?

  func invalidate(with error: Error) {
    self.error = error
  }

  @ObservationIgnored private let emeal: Emeal

  init() {
    currentBalance = defaults.double(forKey: "emeal.currentbalance")
    lastTransaction = defaults.double(forKey: "emeal.lasttransaction")
    lastScanDate = defaults.object(forKey: "emeal.lastscan") as? Date
    emeal = Emeal(
      localizedStrings: .init(
        alertMessage: NSLocalizedString("emeal.nfc-text", comment: ""),
        nfcReadingError: NSLocalizedString("emeal.nfc-reading-error", comment: ""),
        nfcConnectionError: NSLocalizedString("emeal.nfc-connection-error", comment: "")
      ))
    emeal.delegate = self
  }

  func beginNFCSession() {
    emeal.beginNFCSession()
  }
}
