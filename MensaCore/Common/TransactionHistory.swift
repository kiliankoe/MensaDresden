import EmealKit
import Foundation
import os.log

/// The transactions of every Autoload card, one file per card. The card service only returns the last 180 days,
/// so older transactions can't be loaded again.
nonisolated struct TransactionHistory {
  let directory: URL

  private func file(for cardnumber: String) -> JSONFile<[EmealKit.Transaction]> {
    // The card number is whatever the user typed, so it may not be a valid file name.
    let name = cardnumber.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
    return JSONFile(url: directory.appending(path: "\(name).json", directoryHint: .notDirectory))
  }

  /// The card's transactions, newest first, and when they were last added to.
  func stored(for cardnumber: String) -> (transactions: [EmealKit.Transaction], date: Date)? {
    do {
      return try file(for: cardnumber).read().map { (transactions: $0.value, date: $0.date) }
    } catch {
      Logger.api.error("Failed reading transaction history: \(String(describing: error))")
      return nil
    }
  }

  /// Adds fetched transactions to the stored ones and returns all of them, newest first.
  func add(_ fetched: [EmealKit.Transaction], for cardnumber: String, date: Date)
    -> [EmealKit.Transaction]
  {
    let file = file(for: cardnumber)
    let merged: [EmealKit.Transaction]
    do {
      merged = Self.merge((try file.read()?.value ?? []) + fetched)
    } catch {
      // Writing anyway would replace the history. An update of the app may be able to read it again.
      Logger.api.error("Failed reading transaction history: \(String(describing: error))")
      return Self.merge(fetched)
    }
    do {
      try file.write(merged, date: date)
    } catch {
      Logger.api.error("Failed storing transaction history: \(String(describing: error))")
    }
    return merged
  }

  /// Deletes the transactions of all cards.
  func deleteAll() throws {
    do {
      try FileManager.default.removeItem(at: directory)
    } catch CocoaError.fileNoSuchFile {
      // Nothing has been stored yet.
    }
  }

  /// Newest first. Of transactions with the same ID, the last one wins.
  private static func merge(_ transactions: [EmealKit.Transaction]) -> [EmealKit.Transaction] {
    Dictionary(transactions.map { ($0.transactionID, $0) }, uniquingKeysWith: { $1 })
      .values
      .sorted { ($0.date, $0.id) > ($1.date, $1.id) }
  }
}
