import Foundation
import os.log

nonisolated extension Logger {
  private static let subsystem = Bundle.main.bundleIdentifier!

  static let breadcrumb = Logger(subsystem: subsystem, category: "Breadcrumb")
  static let api = Logger(subsystem: subsystem, category: "API")
  static let locationManager = Logger(subsystem: subsystem, category: "LocationManager")
  static let settings = Logger(subsystem: subsystem, category: "Settings")
  static let newsfeed = Logger(subsystem: subsystem, category: "Newsfeed")
  static let widgets = Logger(subsystem: subsystem, category: "Widgets")
  static let intents = Logger(subsystem: subsystem, category: "Intents")
}
