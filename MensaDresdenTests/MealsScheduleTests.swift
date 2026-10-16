import EmealKit
import Foundation
import Testing

struct MealsScheduleTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()

    private var calendar: Calendar { Self.calendar }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func cutoffIs15() {
        #expect(MealsSchedule.cutoffHour == 15)
    }

    // MARK: candidateDays

    @Test(arguments: [(0, 0), (9, 30), (14, 59)])
    func beforeCutoffStartsToday(hour: Int, minute: Int) {
        let days = MealsSchedule.candidateDays(now: date(2026, 10, 14, hour, minute), calendar: calendar)
        #expect(days == [date(2026, 10, 14), date(2026, 10, 15), date(2026, 10, 16)])
    }

    @Test(arguments: [(15, 0), (18, 45), (23, 59)])
    func atOrAfterCutoffStartsTomorrow(hour: Int, minute: Int) {
        let days = MealsSchedule.candidateDays(now: date(2026, 10, 14, hour, minute), calendar: calendar)
        #expect(days == [date(2026, 10, 15), date(2026, 10, 16), date(2026, 10, 17)])
    }

    @Test(arguments: 0...5)
    func returnsRequestedNumberOfConsecutiveStartsOfDay(count: Int) {
        let days = MealsSchedule.candidateDays(now: date(2026, 12, 30, 16), calendar: calendar, count: count)
        #expect(days.count == count)
        for (offset, day) in days.enumerated() {
            #expect(day == calendar.date(byAdding: .day, value: offset + 1, to: date(2026, 12, 30)))
            #expect(day == calendar.startOfDay(for: day))
        }
    }

    /// 2026-03-29 has 23 hours and 2026-10-25 has 25 hours in Berlin.
    @Test(arguments: [(3, 28, 3, 29), (10, 24, 10, 25)])
    func spansDSTTransitions(month: Int, day: Int, dstMonth: Int, dstDay: Int) {
        let after = MealsSchedule.candidateDays(now: date(2026, month, day, 16), calendar: calendar)
        #expect(after == [date(2026, dstMonth, dstDay), date(2026, dstMonth, dstDay + 1), date(2026, dstMonth, dstDay + 2)])

        let onTransitionDay = MealsSchedule.candidateDays(now: date(2026, dstMonth, dstDay, 14), calendar: calendar)
        #expect(onTransitionDay.first == date(2026, dstMonth, dstDay))
        #expect(onTransitionDay.dropFirst().first == date(2026, dstMonth, dstDay + 1))
    }

    // MARK: nextSwitch

    @Test(arguments: [(0, 0), (8, 15), (14, 59)])
    func nextSwitchBeforeCutoffIsTodayAtCutoff(hour: Int, minute: Int) {
        let next = MealsSchedule.nextSwitch(after: date(2026, 10, 14, hour, minute), calendar: calendar)
        #expect(next == date(2026, 10, 14, 15))
    }

    @Test(arguments: [(15, 0), (15, 1), (23, 59)])
    func nextSwitchAtOrAfterCutoffIsTomorrowAtCutoff(hour: Int, minute: Int) {
        let next = MealsSchedule.nextSwitch(after: date(2026, 10, 14, hour, minute), calendar: calendar)
        #expect(next == date(2026, 10, 15, 15))
    }

    @Test func nextSwitchAcrossDSTUsesWallClockTime() {
        let springNow = date(2026, 3, 28, 16)
        let spring = MealsSchedule.nextSwitch(after: springNow, calendar: calendar)
        #expect(spring == date(2026, 3, 29, 15))
        #expect(spring.timeIntervalSince(springNow) == 22 * 3600)

        let autumnNow = date(2026, 10, 24, 16)
        let autumn = MealsSchedule.nextSwitch(after: autumnNow, calendar: calendar)
        #expect(autumn == date(2026, 10, 25, 15))
        #expect(autumn.timeIntervalSince(autumnNow) == 24 * 3600)
    }

    @Test(arguments: [(2026, 10, 14, 9), (2026, 10, 14, 15), (2026, 3, 28, 20), (2026, 12, 31, 18)])
    func firstCandidateChangesExactlyAtNextSwitch(year: Int, month: Int, day: Int, hour: Int) {
        let now = date(year, month, day, hour)
        let next = MealsSchedule.nextSwitch(after: now, calendar: calendar)
        #expect(next > now)
        let justBefore = MealsSchedule.candidateDays(now: next.addingTimeInterval(-1), calendar: calendar, count: 1)
        let atSwitch = MealsSchedule.candidateDays(now: next, calendar: calendar, count: 1)
        #expect(justBefore == MealsSchedule.candidateDays(now: now, calendar: calendar, count: 1))
        #expect(atSwitch.first == calendar.date(byAdding: .day, value: 1, to: justBefore.first!))
    }

    // MARK: firstDayWithMeals

    private var days: [Date] { [date(2026, 10, 14), date(2026, 10, 15), date(2026, 10, 16)] }

    @Test(arguments: 0..<3)
    func returnsFirstNonEmptyDayAndStopsFetching(hit: Int) async throws {
        var fetched: [Date] = []
        let result = try await MealsSchedule.firstDayWithMeals(in: days) { day in
            fetched.append(day)
            // Later days also have meals, so stopping early is observable.
            return day >= days[hit] ? [makeMeal()] : []
        }
        #expect(result?.day == days[hit])
        #expect(fetched == Array(days.prefix(hit + 1)))
    }

    @Test func returnsMealsOfTheFoundDay() async throws {
        let expected = [makeMeal(id: 7, notes: [Notes.vegan])]
        let result = try await MealsSchedule.firstDayWithMeals(in: days) { day in
            day == days[1] ? expected : []
        }
        #expect(result?.meals == expected)
    }

    @Test func returnsNilWhenAllDaysAreEmpty() async throws {
        var fetched: [Date] = []
        let result = try await MealsSchedule.firstDayWithMeals(in: days) { day in
            fetched.append(day)
            return []
        }
        #expect(result == nil)
        #expect(fetched == days)
    }

    @Test func returnsNilForNoDays() async throws {
        var calls = 0
        let result = try await MealsSchedule.firstDayWithMeals(in: []) { _ in
            calls += 1
            return [makeMeal()]
        }
        #expect(result == nil)
        #expect(calls == 0)
    }

    private struct FetchError: Error {}

    @Test func propagatesFetchErrors() async {
        await #expect(throws: FetchError.self) {
            _ = try await MealsSchedule.firstDayWithMeals(in: days) { day in
                if day == days[1] { throw FetchError() }
                return []
            }
        }
    }

    @Test func errorAfterFoundDayIsNotReached() async throws {
        let result = try await MealsSchedule.firstDayWithMeals(in: days) { day in
            if day == days[0] { return [makeMeal()] }
            throw FetchError()
        }
        #expect(result?.day == days[0])
    }
}
