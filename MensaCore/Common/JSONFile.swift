import Foundation

/// A value stored as JSON, with the date it was loaded on.
nonisolated struct JSONFile<Value: Codable> {
  private struct Content: Codable {
    let date: Date
    let value: Value
  }

  let url: URL

  /// The stored value, or nil if there's no file yet.
  func read() throws -> (value: Value, date: Date)? {
    let data: Data
    do {
      data = try Data(contentsOf: url)
    } catch CocoaError.fileReadNoSuchFile {
      return nil
    }
    let content = try JSONDecoder().decode(Content.self, from: data)
    return (content.value, content.date)
  }

  func write(_ value: Value, date: Date) throws {
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try JSONEncoder().encode(Content(date: date, value: value)).write(to: url, options: .atomic)
  }
}

nonisolated extension URL {
  /// Where the app keeps its data, in the app group like its other data.
  static var mensaDresdenStorage: URL {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: "group.io.kilian.MensaDresden")?
      .appending(path: "Library/Application Support", directoryHint: .isDirectory)
      ?? .applicationSupportDirectory
  }
}
