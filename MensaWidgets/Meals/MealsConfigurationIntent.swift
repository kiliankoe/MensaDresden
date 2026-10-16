import AppIntents
import EmealKit

struct CanteenEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "widget.meals.canteen-entity")
    static let defaultQuery = CanteenQuery()

    let id: Int
    let name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct CanteenQuery: EntityQuery {
    func entities(for identifiers: [Int]) async throws -> [CanteenEntity] {
        let cachedNames = WidgetData.cachedCanteenNames
        if identifiers.allSatisfy({ cachedNames[$0] != nil }) {
            return identifiers.compactMap { id in cachedNames[id].map { CanteenEntity(id: id, name: $0) } }
        }
        return try await suggestedEntities().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [CanteenEntity] {
        try await WidgetData.canteens().map { CanteenEntity(id: $0.id, name: $0.name) }
    }
}

struct MealsConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "widget.meals.intent.title"
    static let description = IntentDescription("widget.meals.intent.description")

    @Parameter(title: "widget.meals.intent.canteens")
    var canteens: [CanteenEntity]?
}
