import EmealKit
import Foundation
import Testing

struct TransactionHistoryTests {
  private let date = Date(timeIntervalSince1970: 1_790_000_000)

  /// Runs `body` with a directory that does not exist yet and is removed afterwards.
  private func withTemporaryDirectory(_ body: (URL) throws -> Void) throws {
    let parent = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: parent) }
    try body(parent.appending(path: "history"))
  }

  /// Higher numbers are newer.
  private func transaction(_ number: Int, amount: Double = -1) -> EmealKit.Transaction {
    makeTransaction(number, date: date.addingTimeInterval(Double(number)), amount: amount)
  }

  @Test func addMergesIntoStoredTransactions() throws {
    try withTemporaryDirectory { directory in
      let history = TransactionHistory(directory: directory)
      _ = history.add([transaction(2), transaction(3), transaction(1)], for: "1", date: date)

      let later = date.addingTimeInterval(3600)
      let merged = history.add(
        [transaction(3, amount: -9), transaction(4)], for: "1", date: later)
      // A new instance, as after the next launch.
      let stored = try #require(TransactionHistory(directory: directory).stored(for: "1"))

      for transactions in [merged, stored.transactions] {
        #expect(transactions.map(\.transactionID) == ["tx4", "tx3", "tx2", "tx1"])
        #expect(transactions.map(\.amount) == [-1, -9, -1, -1])
      }
      #expect(stored.date == later)
    }
  }

  /// Covers card numbers that would share a file or leave the directory if used as a file name.
  @Test func cardsAreStoredSeparatelyUntilDeleted() throws {
    try withTemporaryDirectory { directory in
      let history = TransactionHistory(directory: directory)
      try history.deleteAll()
      let cards = ["12", "1/2", ".."]

      for (number, card) in cards.enumerated() {
        #expect(history.stored(for: card) == nil)
        _ = history.add([transaction(number)], for: card, date: date)
      }
      for (number, card) in cards.enumerated() {
        #expect(
          history.stored(for: card)?.transactions.map(\.transactionID) == ["tx\(number)"],
          "card \(card)")
      }

      try history.deleteAll()
      for card in cards {
        #expect(history.stored(for: card) == nil, "card \(card)")
      }
    }
  }

  @Test func failedWriteStillReturnsStoredTransactions() throws {
    try withTemporaryDirectory { directory in
      let history = TransactionHistory(directory: directory)
      _ = history.add([transaction(1)], for: "1", date: date)
      let manager = FileManager.default
      try manager.setAttributes([.posixPermissions: 0o500], ofItemAtPath: directory.path)
      defer { try? manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path) }

      let added = history.add([transaction(2)], for: "1", date: date)
      #expect(added.map(\.transactionID) == ["tx2", "tx1"])
    }
  }

  enum Damage: CaseIterable {
    case garbage, noReadPermission
  }

  @Test(arguments: Damage.allCases)
  func unreadableFileIsNotOverwritten(damage: Damage) throws {
    try withTemporaryDirectory { directory in
      let history = TransactionHistory(directory: directory)
      _ = history.add([transaction(1)], for: "1", date: date)

      let manager = FileManager.default
      let file = try #require(
        manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).first)
      if damage == .garbage { try Data("garbage".utf8).write(to: file) }
      let contents = try Data(contentsOf: file)
      if damage == .noReadPermission {
        try manager.setAttributes([.posixPermissions: 0o000], ofItemAtPath: file.path)
      }

      #expect(history.stored(for: "1") == nil)
      let added = history.add([transaction(2)], for: "1", date: date)
      #expect(added.map(\.transactionID) == ["tx2"])

      try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
      #expect(try Data(contentsOf: file) == contents)
    }
  }
}
