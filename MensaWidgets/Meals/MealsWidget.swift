import SwiftUI
import WidgetKit
import EmealKit

struct MealsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "MealsWidget", intent: MealsConfigurationIntent.self, provider: MealsProvider()) { entry in
            MealsWidgetView(entry: entry)
        }
        .configurationDisplayName("widget.meals.name")
        .description("widget.meals.description")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}

struct MealsWidgetView: View {
    let entry: MealsEntry

    @Environment(\.widgetFamily) private var family

    private var sections: ArraySlice<MealsEntry.Section> {
        entry.sections.prefix(family.canteenLimit)
    }

    var body: some View {
        if let first = sections.first {
            switch family {
            case .accessoryInline:
                inline(first)
            case .accessoryRectangular:
                rectangular(first)
            case .systemSmall:
                if let meal = first.meals.first {
                    hero(first, meal: meal)
                } else {
                    // Links don't work in small widgets.
                    rows(sections)
                        .widgetURL(WidgetLink.canteen(id: first.canteenId))
                }
            default:
                rows(sections)
            }
        } else {
            Text("widget.meals.no-canteens")
                .font(family.isAccessory ? .caption : .footnote)
                .foregroundStyle(.secondary)
                .containerBackground(.fill.tertiary, for: .widget)
        }
    }

    // MARK: Accessories

    private func inline(_ section: MealsEntry.Section) -> some View {
        Group {
            if let meal = section.meals.first {
                Text(verbatim: [meal.emoji, meal.allergenStrippedTitle].compactMap { $0 }.joined(separator: " "))
            } else {
                Text(verbatim: section.canteenName)
            }
        }
        .widgetURL(WidgetLink.canteen(id: section.canteenId))
        .containerBackground(.clear, for: .widget)
    }

    private func rectangular(_ section: MealsEntry.Section) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            header(section)
            content(of: section) { meals in
                ForEach(meals) { meal in
                    Text(verbatim: meal.allergenStrippedTitle)
                        .font(.caption)
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetLink.canteen(id: section.canteenId))
        .containerBackground(.clear, for: .widget)
    }

    // MARK: Small

    private func hero(_ section: MealsEntry.Section, meal: Meal) -> some View {
        let image = entry.images[meal.id]
        let remaining = section.meals.count - 1
        return VStack(alignment: .leading, spacing: 4) {
            header(section)
            Spacer(minLength: 0)
            if image == nil, let emoji = meal.emoji {
                Text(verbatim: emoji)
                    .font(.system(size: 44))
                Spacer(minLength: 0)
            }
            Text(verbatim: meal.allergenStrippedTitle)
                .font(.subheadline.weight(.semibold))
                .lineLimit(3)
                .minimumScaleFactor(0.8)
            if remaining > 0 {
                Text(verbatim: "+\(remaining)")
                    .font(.caption2.bold())
                    .opacity(0.8)
            }
        }
        .foregroundStyle(image == nil ? Color.primary : Color.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(WidgetLink.canteen(id: section.canteenId))
        .containerBackground(for: .widget) {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .overlay {
                        // Keeps the white text readable on bright photos.
                        LinearGradient(
                            colors: [.black.opacity(0.45), .clear, .black.opacity(0.75)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
            } else {
                Color(.secondarySystemBackground)
            }
        }
    }

    // MARK: Medium & Large

    private func rows(_ sections: ArraySlice<MealsEntry.Section>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(sections) { section in
                Link(destination: WidgetLink.canteen(id: section.canteenId)) {
                    VStack(alignment: .leading, spacing: 4) {
                        header(section)
                        content(of: section) { meals in
                            ForEach(meals) { meal in
                                row(meal)
                            }
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private func row(_ meal: Meal) -> some View {
        HStack(spacing: 10) {
            thumbnail(meal)
            Text(verbatim: meal.allergenStrippedTitle)
                .font(.caption)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func thumbnail(_ meal: Meal) -> some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(.fill.tertiary)
            .frame(width: 32, height: 32)
            .overlay {
                if let image = entry.images[meal.id] {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Text(verbatim: meal.emoji ?? "🍽️")
                        .font(.title3)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // MARK: Shared

    private func header(_ section: MealsEntry.Section) -> some View {
        HStack(spacing: 4) {
            Text(verbatim: section.canteenName)
                .font(.caption.bold())
                .foregroundStyle(family == .systemMedium || family == .systemLarge ? Color.emealGreen : Color.primary)
                .lineLimit(1)
            if let day = section.day {
                Spacer(minLength: 4)
                Text(verbatim: dayLabel(for: day))
                    .font(.caption2)
                    .opacity(0.7)
                    .lineLimit(1)
            }
        }
    }

    /// Shows the meals that fit the widget, or why there are none.
    @ViewBuilder
    private func content<Meals: View>(of section: MealsEntry.Section, @ViewBuilder meals: (ArraySlice<Meal>) -> Meals) -> some View {
        switch section.content {
        case .meals(_, let all) where all.isEmpty:
            message("widget.meals.no-matching-meals")
        case .meals:
            meals(section.shownMeals(in: family, sectionCount: sections.count))
        case .soldOut:
            message("widget.meals.sold-out")
        case .noMeals:
            message("widget.meals.no-meals")
        case .failed:
            message("widget.meals.failed")
        }
    }

    private func message(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private func dayLabel(for day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) {
            return Formatter.stringForRelativeDate(offsetFromTodayBy: 0, context: .beginningOfSentence)
        }
        if calendar.isDateInTomorrow(day) {
            return Formatter.stringForRelativeDate(offsetFromTodayBy: 1, context: .beginningOfSentence)
        }
        return day.formatted(.dateTime.weekday(.wide))
    }
}

private extension WidgetFamily {
    var isAccessory: Bool {
        [.accessoryRectangular, .accessoryInline, .accessoryCircular].contains(self)
    }
}

#Preview(as: .systemSmall) {
    MealsWidget()
} timeline: {
    MealsEntry.placeholder
}

#Preview(as: .systemMedium) {
    MealsWidget()
} timeline: {
    MealsEntry.placeholder
}

#Preview(as: .systemLarge) {
    MealsWidget()
} timeline: {
    MealsEntry.placeholder
}
