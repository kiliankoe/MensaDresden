import Foundation
import EmealKit

enum MealsSchedule {
    /// Lunch is over at most canteens by then, so the next day's menu is more relevant.
    static let cutoffHour = 15

    static func candidateDays(now: Date, calendar: Calendar, count: Int = 3) -> [Date] {
        let today = calendar.startOfDay(for: now)
        let firstOffset = calendar.component(.hour, from: now) < cutoffHour ? 0 : 1
        return (0..<max(count, 0)).compactMap { offset in
            calendar.date(byAdding: .day, value: firstOffset + offset, to: today)
        }
    }

    static func nextSwitch(after now: Date, calendar: Calendar) -> Date {
        let todaysCutoff = calendar.date(bySettingHour: cutoffHour, minute: 0, second: 0, of: now)!
        if now < todaysCutoff {
            return todaysCutoff
        }
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        return calendar.date(bySettingHour: cutoffHour, minute: 0, second: 0, of: tomorrow)!
    }

    static func firstDayWithMeals(in days: [Date], fetch: (Date) async throws -> [Meal]) async throws -> (day: Date, meals: [Meal])? {
        for day in days {
            let meals = try await fetch(day)
            if !meals.isEmpty {
                return (day, meals)
            }
        }
        return nil
    }
}
