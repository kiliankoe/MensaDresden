import EmealKit
import Foundation

nonisolated extension Meal {
  var allergenStrippedTitle: String {
    self.name.replacingOccurrences(
      of: #" ?(\((?:[A-N]\d?(?:, ?)?)+\))"#, with: "", options: .regularExpression)
  }
}
