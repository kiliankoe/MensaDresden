import UIKit
import ImageIO
import WidgetKit
import EmealKit
import os.log

struct MealsEntry: TimelineEntry {
    struct Section: Identifiable {
        enum Content {
            case meals(day: Date, meals: [Meal])
            /// Meals matching the user's preferences exist, but all are sold out.
            case soldOut(day: Date)
            case noMeals
            case failed
        }

        let canteenId: Int
        let canteenName: String
        let content: Content

        var id: Int { canteenId }
    }

    let date: Date
    /// Empty if no canteen is configured and the user has no favorites.
    let sections: [Section]
    /// Downscaled photos of the shown meals by meal ID. Widgets can't load images while rendering.
    var images: [Int: UIImage] = [:]

    static let placeholder = MealsEntry(
        date: Date(),
        sections: [
            Section(canteenId: 4, canteenName: "Alte Mensa", content: .meals(day: Date(), meals: Meal.examples)),
            Section(canteenId: 2, canteenName: "Neue Mensa", content: .meals(day: Date(), meals: Meal.examples)),
            Section(canteenId: 6, canteenName: "Mensa Matrix", content: .meals(day: Date(), meals: Meal.examples)),
        ]
    )
}

struct MealsProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> MealsEntry {
        .placeholder
    }

    func snapshot(for configuration: MealsConfigurationIntent, in context: Context) async -> MealsEntry {
        if context.isPreview {
            return .placeholder
        }
        return await entry(for: configuration, family: context.family, now: Date())
    }

    func timeline(for configuration: MealsConfigurationIntent, in context: Context) async -> Timeline<MealsEntry> {
        let now = Date()
        let entry = await entry(for: configuration, family: context.family, now: now)
        // Refresh hourly so sold out meals disappear, at the cutoff to switch to the next day, and at midnight so
        // "Tomorrow" becomes "Today".
        let calendar = Calendar.current
        let nextSwitch = MealsSchedule.nextSwitch(after: now, calendar: calendar)
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        let nextRefresh = min(nextSwitch, midnight, now.addingTimeInterval(60 * 60))
        return Timeline(entries: [entry], policy: .after(nextRefresh))
    }

    private func entry(for configuration: MealsConfigurationIntent, family: WidgetFamily, now: Date) async -> MealsEntry {
        let defaults = UserDefaults.mensaDresdenGroup
        let allCanteens: [Canteen]
        do {
            allCanteens = try await WidgetData.canteens()
        } catch {
            Logger.widgets.error("Failed loading canteens: \(String(describing: error))")
            // Still name the canteens that would be shown, so the widget explains what failed.
            let configured = (configuration.canteens ?? []).map { (id: $0.id, name: $0.name) }
            let cachedNames = WidgetData.cachedCanteenNames
            let favorites = (defaults.stringArray(forKey: "favoriteCanteens") ?? []).compactMap { name in
                cachedNames.first { $0.value == name }.map { (id: $0.key, name: name) }
            }
            let sections = (configured.isEmpty ? favorites : configured).prefix(family.canteenLimit).map {
                MealsEntry.Section(canteenId: $0.id, canteenName: $0.name, content: .failed)
            }
            return MealsEntry(date: now, sections: Array(sections))
        }

        let canteens = CanteenSelection.resolve(
            configuredIDs: configuration.canteens?.map(\.id) ?? [],
            favoriteNames: defaults.stringArray(forKey: "favoriteCanteens") ?? [],
            canteens: allCanteens,
            limit: family.canteenLimit
        )
        let preferences = MealPreferences(defaults: defaults)
        let days = MealsSchedule.candidateDays(now: now, calendar: .current)

        let sections = await withTaskGroup(of: (Int, MealsEntry.Section).self) { group in
            for (index, canteen) in canteens.enumerated() {
                group.addTask {
                    (index, await section(for: canteen, days: days, preferences: preferences))
                }
            }
            var sections: [(Int, MealsEntry.Section)] = []
            for await section in group {
                sections.append(section)
            }
            return sections.sorted { $0.0 < $1.0 }.map(\.1)
        }

        let images = await loadImages(for: sections, family: family)
        return MealsEntry(date: now, sections: sections, images: images)
    }

    private func loadImages(for sections: [MealsEntry.Section], family: WidgetFamily) async -> [Int: UIImage] {
        // Small shows one meal as a full-size photo, medium and large show thumbnails, accessories none.
        let maxPixelSize: Int
        switch family {
        case .systemSmall: maxPixelSize = 600
        case .systemMedium, .systemLarge, .systemExtraLarge: maxPixelSize = 150
        default: return [:]
        }
        let meals = sections
            .flatMap { $0.shownMeals(in: family, sectionCount: sections.count) }
            .filter { !$0.imageIsPlaceholder }

        return await withTaskGroup(of: (Int, UIImage?).self) { group in
            for meal in meals {
                group.addTask {
                    (meal.id, await Self.image(from: meal.image, maxPixelSize: maxPixelSize))
                }
            }
            var images: [Int: UIImage] = [:]
            for await (id, image) in group {
                images[id] = image
            }
            return images
        }
    }

    private static func image(from url: URL, maxPixelSize: Int) async -> UIImage? {
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            // Downsampling while decoding keeps the extension below its memory limit.
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                      kCGImageSourceCreateThumbnailFromImageAlways: true,
                      kCGImageSourceCreateThumbnailWithTransform: true,
                      kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
                  ] as CFDictionary)
            else { return nil }
            return UIImage(cgImage: image)
        } catch {
            Logger.widgets.error("Failed loading meal image: \(String(describing: error))")
            return nil
        }
    }

    private func section(for canteen: Canteen, days: [Date], preferences: MealPreferences) async -> MealsEntry.Section {
        do {
            guard let (day, meals) = try await MealsSchedule.firstDayWithMeals(in: days, fetch: { day in
                try await WidgetData.meals(for: canteen.id, on: day)
            }) else {
                return MealsEntry.Section(canteenId: canteen.id, canteenName: canteen.name, content: .noMeals)
            }
            let matchingMeals = meals.filter(preferences.allows)
            let availableMeals = matchingMeals.filter { !($0.isSoldOut ?? false) }
            let content: MealsEntry.Section.Content = !matchingMeals.isEmpty && availableMeals.isEmpty
                ? .soldOut(day: day)
                : .meals(day: day, meals: availableMeals)
            return MealsEntry.Section(canteenId: canteen.id, canteenName: canteen.name, content: content)
        } catch {
            Logger.widgets.error("Failed loading meals for \(canteen.id): \(String(describing: error))")
            return MealsEntry.Section(canteenId: canteen.id, canteenName: canteen.name, content: .failed)
        }
    }
}

extension MealsEntry.Section {
    var meals: [Meal] {
        if case .meals(_, let meals) = content { return meals }
        return []
    }

    var day: Date? {
        switch content {
        case .meals(let day, _), .soldOut(let day): day
        case .noMeals, .failed: nil
        }
    }

    func shownMeals(in family: WidgetFamily, sectionCount: Int) -> ArraySlice<Meal> {
        meals.prefix(family.mealLimit(sectionCount: sectionCount))
    }
}

extension WidgetFamily {
    var canteenLimit: Int {
        switch self {
        case .systemLarge, .systemExtraLarge: return 3
        default: return 1
        }
    }

    /// Fits the meal rows of all sections into the widget's height.
    func mealLimit(sectionCount: Int) -> Int {
        switch self {
        case .systemSmall, .accessoryInline: return 1
        case .accessoryRectangular: return 2
        case .systemMedium: return 3
        default: return [6, 3, 2][min(max(sectionCount, 1), 3) - 1]
        }
    }
}
