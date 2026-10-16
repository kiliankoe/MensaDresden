import EmealKit
import Foundation
import Testing

struct CanteenSelectionTests {
    private let canteens = [
        makeCanteen(id: 2, name: "Neue Mensa"),
        makeCanteen(id: 4, name: "Alte Mensa"),
        makeCanteen(id: 9, name: "Mensa Siedepunkt"),
        makeCanteen(id: 29, name: "BioMensa U-Boot"),
    ]

    private func ids(_ result: [Canteen]) -> [Int] { result.map(\.id) }

    @Test func configuredIDsInConfiguredOrder() {
        let result = CanteenSelection.resolve(configuredIDs: [29, 2, 9], favoriteNames: ["Alte Mensa"],
                                              canteens: canteens, limit: 10)
        #expect(ids(result) == [29, 2, 9])
    }

    @Test func fallsBackToFavoritesInFavoriteOrder() {
        let result = CanteenSelection.resolve(configuredIDs: [], favoriteNames: ["Mensa Siedepunkt", "Neue Mensa"],
                                              canteens: canteens, limit: 10)
        #expect(ids(result) == [9, 2])
    }

    @Test func dropsUnknownIDs() {
        let result = CanteenSelection.resolve(configuredIDs: [99, 4, 100], favoriteNames: [],
                                              canteens: canteens, limit: 10)
        #expect(ids(result) == [4])
    }

    @Test func dropsUnknownFavoriteNames() {
        let result = CanteenSelection.resolve(configuredIDs: [], favoriteNames: ["Gone", "Alte Mensa"],
                                              canteens: canteens, limit: 10)
        #expect(ids(result) == [4])
    }

    /// Configured IDs take precedence even when none of them resolve.
    @Test func doesNotFallBackToFavoritesWhenConfiguredIDsAreAllUnknown() {
        let result = CanteenSelection.resolve(configuredIDs: [99], favoriteNames: ["Alte Mensa"],
                                              canteens: canteens, limit: 10)
        #expect(result.isEmpty)
    }

    @Test func emptyInputsYieldNothing() {
        #expect(CanteenSelection.resolve(configuredIDs: [], favoriteNames: [], canteens: canteens, limit: 4).isEmpty)
        #expect(CanteenSelection.resolve(configuredIDs: [2], favoriteNames: ["Neue Mensa"], canteens: [], limit: 4).isEmpty)
    }

    @Test(arguments: 0...5)
    func respectsLimitForConfiguredIDs(limit: Int) {
        let configured = [9, 99, 2, 29, 4]
        let result = CanteenSelection.resolve(configuredIDs: configured, favoriteNames: [], canteens: canteens, limit: limit)
        #expect(ids(result) == Array([9, 2, 29, 4].prefix(limit)))
    }

    @Test(arguments: 0...5)
    func respectsLimitForFavorites(limit: Int) {
        let favorites = ["BioMensa U-Boot", "Gone", "Alte Mensa", "Neue Mensa", "Mensa Siedepunkt"]
        let result = CanteenSelection.resolve(configuredIDs: [], favoriteNames: favorites, canteens: canteens, limit: limit)
        #expect(ids(result) == Array([29, 4, 2, 9].prefix(limit)))
    }
}
