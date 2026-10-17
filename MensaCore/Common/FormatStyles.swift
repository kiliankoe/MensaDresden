import Foundation

nonisolated extension FormatStyle where Self == FloatingPointFormatStyle<Double>.Currency {
  /// Prices and Emeal balances, which are always in euros.
  static var euros: Self { .currency(code: "EUR") }
}

nonisolated extension Date {
  /// Names a day relative to today, such as "Today" or "Tomorrow", capitalized for use as a label.
  /// `Date.RelativeFormatStyle` can only be limited to whole days from iOS 18 on.
  static func relativeDayName(daysFromToday days: Int) -> String {
    let formatter = RelativeDateTimeFormatter()
    formatter.dateTimeStyle = .named
    formatter.formattingContext = .beginningOfSentence
    return formatter.localizedString(from: DateComponents(day: days))
  }
}
