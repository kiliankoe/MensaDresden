import EmealKit
import Foundation
import Testing

struct EmealBalanceTests {
    private let base = Date(timeIntervalSince1970: 1_790_000_000)

    private func hours(_ h: Double) -> Date { base.addingTimeInterval(h * 3600) }

    private func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }

    @Test func withoutScanDateReturnsScannedBalance() {
        let txs = [makeTransaction(1, date: hours(1), amount: -3.5)]
        #expect(EmealBalance.estimate(scannedBalance: 12.3, scanDate: nil, transactions: txs) == 12.3)
    }

    @Test func withoutTransactionsReturnsScannedBalance() {
        #expect(EmealBalance.estimate(scannedBalance: 12.3, scanDate: hours(0), transactions: []) == 12.3)
    }

    @Test func addsTransactionsAfterScan() {
        let txs = [
            makeTransaction(1, date: hours(-48), amount: -4.0),
            makeTransaction(2, date: hours(2), amount: -3.25),
            makeTransaction(3, date: hours(5), amount: 10.0),
            makeTransaction(4, date: hours(7), amount: -2.5),
        ]
        let result = EmealBalance.estimate(scannedBalance: 5.0, scanDate: hours(0), transactions: txs)
        #expect(isClose(result, 5.0 - 3.25 + 10.0 - 2.5))
    }

    @Test func ignoresTransactionsBeforeOrAtScan() {
        let txs = [
            makeTransaction(1, date: hours(-1), amount: -4.0),
            makeTransaction(2, date: hours(0), amount: -3.0),
        ]
        #expect(EmealBalance.estimate(scannedBalance: 8.0, scanDate: hours(0), transactions: txs) == 8.0)
    }

    /// The list may not reach back to the scan, so transactions since the scan may be missing.
    @Test(arguments: [0.0, -1.0, -24.0])
    func scanNotNewerThanOldestTransactionReturnsScannedBalance(scanOffset: Double) {
        let txs = [
            makeTransaction(1, date: hours(0), amount: -3.0),
            makeTransaction(2, date: hours(3), amount: -2.0),
        ]
        let result = EmealBalance.estimate(scannedBalance: 9.0, scanDate: hours(scanOffset), transactions: txs)
        #expect(result == 9.0)
    }

    @Test func scanAfterAllTransactionsReturnsScannedBalance() {
        let txs = [
            makeTransaction(1, date: hours(-5), amount: -3.0),
            makeTransaction(2, date: hours(-2), amount: 20.0),
        ]
        #expect(EmealBalance.estimate(scannedBalance: 9.0, scanDate: hours(0), transactions: txs) == 9.0)
    }

    @Test(arguments: 0..<6)
    func orderOfTransactionsDoesNotMatter(seed: Int) {
        let txs = [
            makeTransaction(1, date: hours(-10), amount: -1.0),
            makeTransaction(2, date: hours(1), amount: -2.0),
            makeTransaction(3, date: hours(2), amount: 15.0),
            makeTransaction(4, date: hours(3), amount: -4.5),
        ]
        var rng = SeededGenerator(seed: UInt64(seed))
        let shuffled = txs.shuffled(using: &rng)
        let result = EmealBalance.estimate(scannedBalance: 3.0, scanDate: hours(0), transactions: shuffled)
        #expect(isClose(result, 3.0 - 2.0 + 15.0 - 4.5))
    }

    @Test(arguments: [(2.0, -5.0), (0.0, -0.01), (1.0, -1.0)])
    func neverNegative(scanned: Double, spent: Double) {
        let txs = [
            makeTransaction(1, date: hours(-1), amount: -1.0),
            makeTransaction(2, date: hours(1), amount: spent),
        ]
        let result = EmealBalance.estimate(scannedBalance: scanned, scanDate: hours(0), transactions: txs)
        #expect(result >= 0)
        #expect(isClose(result, max(0, scanned + spent)))
    }
}

/// Deterministic generator so shuffled inputs are reproducible.
private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
