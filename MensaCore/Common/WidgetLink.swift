import Foundation

/// URLs the app handles in `AppView` when a widget is tapped or an App Intent opens a canteen.
enum WidgetLink {
  static let emeal = URL(string: "mensadresden://emeal")!

  static func canteen(id: Int) -> URL {
    URL(string: "mensadresden://canteen/\(id)")!
  }
}
