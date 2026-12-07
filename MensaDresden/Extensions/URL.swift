import Foundation

extension URL: Identifiable {
  public var id: String { self.absoluteString }
}

extension URL {
  static let autoloadInformation = URL(
    string: "https://www.studentenwerk-dresden.de/mensen/emeal-autoload.html")!
}
