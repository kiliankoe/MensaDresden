import Foundation
import EmealKit

extension Meal {
    var allergenStrippedTitle: String {
        self.name.replacingOccurrences(of: #" ?(\((?:[A-N]\d?(?:, ?)?)+\))"#, with: "", options: .regularExpression)
    }
}
