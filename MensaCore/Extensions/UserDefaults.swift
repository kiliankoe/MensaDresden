import Foundation

nonisolated extension UserDefaults {
  // UserDefaults is documented as thread-safe, but not marked Sendable.
  nonisolated(unsafe) static let mensaDresdenGroup = UserDefaults(
    suiteName: "group.io.kilian.MensaDresden")!

  func moveValues(forKeys keys: [String], to destination: UserDefaults) {
    for key in keys {
      guard let value = object(forKey: key) else { continue }
      destination.set(value, forKey: key)
      removeObject(forKey: key)
    }
  }
}
