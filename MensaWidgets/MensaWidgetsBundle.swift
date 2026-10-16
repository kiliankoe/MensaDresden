import SwiftUI
import WidgetKit

@main
struct MensaWidgetsBundle: WidgetBundle {
    var body: some Widget {
        MealsWidget()
        EmealWidget()
    }
}

/// URLs the app handles in `AppView` when a widget is tapped.
enum WidgetLink {
    static let emeal = URL(string: "mensadresden://emeal")!

    static func canteen(id: Int) -> URL {
        URL(string: "mensadresden://canteen/\(id)")!
    }
}
