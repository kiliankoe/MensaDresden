import EmealKit
import Foundation

struct CardserviceErrorWrapper: LocalizedError {
  var error: CardserviceError

  var errorDescription: String? {
    switch self.error {
    case .network:
      return String(localized: "emeal.error.network")
    case .invalidURL, .invalidLoginCredentials:
      return String(localized: "emeal.error.invalid-credentials")
    case .server(let statusCode):
      return String(format: String(localized: "emeal.error.server"), locale: .current, statusCode)
    case .decoding:
      return String(localized: "emeal.error.decoding")
    case .noCardDetails:
      return String(localized: "emeal.error.no-card-details")
    case .rateLimited:
      return String(localized: "emeal.error.rate-limited")
    }
  }
}
