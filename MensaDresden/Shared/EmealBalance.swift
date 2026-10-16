import Foundation
import EmealKit

enum EmealBalance {
    /// Adds Autoload transactions newer than the last scan to the scanned balance.
    static func estimate(scannedBalance: Double, scanDate: Date?, transactions: [Transaction]) -> Double {
        // If the scan isn't newer than the oldest known transaction, spending since the scan may be missing from the
        // list, so an estimate would be wrong.
        guard let scanDate,
              let oldestTransactionDate = transactions.map(\.date).min(),
              scanDate > oldestTransactionDate
        else {
            return scannedBalance
        }

        let newerTransactionsSum = transactions
            .filter { $0.date > scanDate }
            .reduce(0) { $0 + $1.amount }

        // Emeal balances can't be negative. This can only be reached if transactions are missing.
        return max(scannedBalance + newerTransactionsSum, 0)
    }
}
