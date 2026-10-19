import Foundation

nonisolated enum WeekOverview {
  /// The next `count` weekdays, starting today. The canteens close on weekends.
  static func days(from now: Date, calendar: Calendar, count: Int = 5) -> [Date] {
    guard count > 0 else { return [] }
    // Weekday numbers instead of `isDateInWeekend`, whose weekend depends on the locale.
    let isWeekend = { [1, 7].contains(calendar.component(.weekday, from: $0)) }
    var days: [Date] = []
    var day = calendar.startOfDay(for: now)
    while days.count < count {
      if !isWeekend(day) {
        days.append(day)
      }
      day = calendar.date(byAdding: .day, value: 1, to: day)!
    }
    return days
  }
}
