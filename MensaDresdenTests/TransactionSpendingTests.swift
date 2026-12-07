import EmealKit
import Foundation
import Testing

struct TransactionSpendingTests {
  private let date = Date(timeIntervalSince1970: 1_790_000_000)

  private func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }

  private func position(_ id: Int, _ name: String, totalPrice: Double) -> Transaction.Position {
    Transaction.Position(
      clientID: 1, id: 1, transactionID: "tx1", positionID: id, name: name, amount: 1,
      price: totalPrice, totalPrice: totalPrice, rating: 0)
  }

  /// Autoload books the top-up into the sale, so the net amount says nothing about the purchase.
  @Test func leavesOutTopUpBookedWithSale() {
    let sale = Transaction(
      clientID: 1, id: 1, transactionID: "tx1", date: date, location: "", register: "",
      kind: .sale, amount: 26.72,
      positions: [
        position(1, "Pasta medium", totalPrice: 2.78),
        position(2, "Aufwertung (SEPA-Lastschrift)", totalPrice: -30.0),
        position(3, "Kaffee", totalPrice: 0.5),
      ])
    #expect(isClose(sale.spending, 3.28))
  }

  @Test func withoutPositionsFallsBackToAmount() {
    #expect(isClose(makeTransaction(1, date: date, amount: -3.5).spending, 3.5))
  }
}
