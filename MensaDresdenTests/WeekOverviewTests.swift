import Foundation
import Testing

struct WeekOverviewTests {
  private static let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
  }()

  private var calendar: Calendar { Self.calendar }

  private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0)
    -> Date
  {
    calendar.date(
      from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
  }

  /// Gregorian weekday numbers: 1 is Sunday, 7 is Saturday.
  private func isWeekend(_ day: Date) -> Bool {
    [1, 7].contains(calendar.component(.weekday, from: day))
  }

  // 2026-10-12 is a Monday, 2026-10-17/18 are Saturday/Sunday.

  @Test(arguments: [(12, 0), (14, 9), (16, 23)])
  func weekdayStartIncludesToday(day: Int, hour: Int) {
    let days = WeekOverview.days(from: date(2026, 10, day, hour, 59), calendar: calendar, count: 1)
    #expect(days == [date(2026, 10, day)])
  }

  @Test(arguments: [(17, 0), (17, 23), (18, 0), (18, 23)])
  func weekendStartsAtNextMonday(day: Int, hour: Int) {
    let days = WeekOverview.days(from: date(2026, 10, day, hour), calendar: calendar)
    #expect(
      days == [
        date(2026, 10, 19), date(2026, 10, 20), date(2026, 10, 21), date(2026, 10, 22),
        date(2026, 10, 23),
      ])
  }

  @Test func thursdayStartWrapsOverWeekend() {
    let days = WeekOverview.days(from: date(2026, 10, 15, 16), calendar: calendar)
    #expect(
      days == [
        date(2026, 10, 15), date(2026, 10, 16), date(2026, 10, 19), date(2026, 10, 20),
        date(2026, 10, 21),
      ])
  }

  /// 2026-12-31 is a Thursday and 2027-01-02 a Saturday.
  @Test func spansYearBoundary() {
    #expect(
      WeekOverview.days(from: date(2026, 12, 31, 12), calendar: calendar, count: 3)
        == [date(2026, 12, 31), date(2027, 1, 1), date(2027, 1, 4)])
    #expect(
      WeekOverview.days(from: date(2027, 1, 2, 12), calendar: calendar, count: 1)
        == [date(2027, 1, 4)])
  }

  /// Berlin switches clocks on Sunday 2026-03-29 and Sunday 2026-10-25.
  @Test(arguments: [(3, 27, 3, 30), (10, 23, 10, 26)])
  func spansDSTTransitions(month: Int, friday: Int, mondayMonth: Int, monday: Int) {
    let days = WeekOverview.days(from: date(2026, month, friday, 18), calendar: calendar, count: 2)
    #expect(days == [date(2026, month, friday), date(2026, mondayMonth, monday)])
  }

  @Test(arguments: [0, -1, -5])
  func nonPositiveCountIsEmpty(count: Int) {
    #expect(WeekOverview.days(from: date(2026, 10, 14), calendar: calendar, count: count).isEmpty)
  }

  @Test func defaultsToFiveDays() {
    #expect(WeekOverview.days(from: date(2026, 10, 14), calendar: calendar).count == 5)
  }

  /// Three weeks each around the year boundary and both DST transitions, at several counts.
  @Test(
    arguments: [(12, 20), (3, 23), (10, 19)].flatMap { month, day in
      (0..<21).map { (month, day, $0) }
    },
    [1, 5, 7, 12])
  func generalProperties(start: (Int, Int, Int), count: Int) {
    let (month, day, offset) = start
    let today = calendar.date(byAdding: .day, value: offset, to: date(2026, month, day))!
    let days = WeekOverview.days(from: today, calendar: calendar, count: count)

    #expect(days.count == count)
    for hour in [7, 15, 23] {
      // Wall-clock time, so 23:30 stays on the same day across DST.
      let later = calendar.date(bySettingHour: hour, minute: 30, second: 0, of: today)!
      #expect(
        WeekOverview.days(from: later, calendar: calendar, count: count) == days,
        "time of day must not matter")
    }

    var expectedFirst = today
    while isWeekend(expectedFirst) {
      expectedFirst = calendar.date(byAdding: .day, value: 1, to: expectedFirst)!
    }
    #expect(days.first == expectedFirst)

    for day in days {
      #expect(day == calendar.startOfDay(for: day))
      #expect(!isWeekend(day))
    }
    for (previous, next) in zip(days, days.dropFirst()) {
      #expect(previous < next)
      // No weekday may be skipped between two consecutive entries.
      var between = calendar.date(byAdding: .day, value: 1, to: previous)!
      while between < next {
        #expect(isWeekend(between))
        between = calendar.date(byAdding: .day, value: 1, to: between)!
      }
    }
  }
}
