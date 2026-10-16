import Foundation
import EmealKit

enum CanteenSelection {
    /// Canteens configured on the widget, falling back to the user's favorites when none are configured.
    static func resolve(configuredIDs: [Int], favoriteNames: [String], canteens: [Canteen], limit: Int) -> [Canteen] {
        let selected: [Canteen]
        if configuredIDs.isEmpty {
            selected = favoriteNames.compactMap { name in canteens.first { $0.name == name } }
        } else {
            selected = configuredIDs.compactMap { id in canteens.first { $0.id == id } }
        }
        return Array(selected.prefix(max(limit, 0)))
    }
}
