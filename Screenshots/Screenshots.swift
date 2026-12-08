import XCTest

class Screenshots: XCTestCase {

  var app: XCUIApplication!

  @MainActor
  override func setUp() async throws {
    continueAfterFailure = false

    app = XCUIApplication()
    app.launchArguments.append("--uitesting")
    app.launchEnvironment = [
      "MENSA_DATA_MODE": "fixtures",
      "favoriteCanteens": "Alte Mensa,MiO - Mensa im Osten",
      "autoloadUsername": "appledemo",
      "autoloadPassword": "appledemo",
      "emeal.currentbalance": "13.37",
      "emeal.lasttransaction": "4.20",
      "emeal.lastscan": "1641205800",  // Jan 03 2022 11:30:00 (CET)
    ]
  }

  @MainActor
  func testTakeScreenshots() throws {
    setupSnapshot(app)
    app.launch()

    // The iPhone Duo shows the menu on its inner display and the rest on the outer one, which
    // suits them better. The names order them within the one Duo set App Store Connect keeps.
    if isDuo && !showsInnerDisplay {
      app.buttons["canteens.week-overview"].tap()
      XCTAssertTrue(
        app.buttons.matching(identifier: "week-overview.menu").firstMatch
          .waitForExistence(timeout: 10))
      capture("01_Week")
      captureCanteens()
      // Last, since the side tab bar has no identifiers and the menu tab's title is localized.
      app.navigate(to: .emeal)
      capture("03_Emeal")
      return
    }
    if isDuo {
      XCTAssertTrue(app.fitsTwoColumns, "Turn the open iPhone Duo to landscape")
    }

    app.openCanteen("Alte Mensa")
    Thread.sleep(forTimeInterval: 1)  // Make sure meals are loaded

    // Every meal detail shows the Gnocchipfanne, a vegan meal.
    if app.fitsTwoColumns {
      // Wide screens show the meal next to the menu, so an empty meal column would waste the shot.
      app.selectMeal(1)
      if isDuo {
        capture("02_Menu")
        return
      }
      capture("01_Menu")
      // Going back to the canteen list closes the meal and leaves its column empty, so there's no
      // canteen list here.
      app.navigate(to: .emeal)
      capture("02_Emeal")
    } else {
      capture("01_Menu")

      app.selectMeal(1)
      capture("03_Meal")

      app.closeMeal()
      captureCanteens()

      app.navigate(to: .emeal)
      capture("02_Emeal")
    }
  }

  @MainActor
  private func captureCanteens() {
    app.goBack()
    app.scrollToTop()
    Thread.sleep(forTimeInterval: 1)  // Let scrolling indicator disappear
    capture("04_Canteens")
  }

  private var isDuo: Bool {
    ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("iPhone Duo") ?? false
  }

  /// Whether the app shows on an open iPhone Duo's inner display. `XCUIScreen.main` is always
  /// the outer one.
  @MainActor
  private var showsInnerDisplay: Bool {
    isDuo && app.windows.firstMatch.frame.size != XCUIScreen.main.screenshot().image.size
  }

  /// Takes a screenshot with fastlane's `snapshot`, and replaces it with the inner display on an
  /// open iPhone Duo.
  @MainActor
  private func capture(_ name: String) {
    snapshot(name)
    guard showsInnerDisplay,
      let device = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"],
      let directory = Snapshot.screenshotsDirectory
    else { return }

    let image = XCUIScreen.screens
      .map { $0.screenshot().image }
      .max { $0.size.width * $0.size.height < $1.size.width * $1.size.height }!
    // The inner display has fractional points, and XCTest crops the last row and column of
    // pixels. App Store Connect only accepts the full panel size.
    let size = CGSize(width: image.size.width.rounded(.up), height: image.size.height.rounded(.up))
    let format = UIGraphicsImageRendererFormat()
    format.scale = image.scale
    // App Store Connect rejects transparency.
    format.opaque = true
    format.preferredRange = .standard
    let png = UIGraphicsImageRenderer(size: size, format: format).pngData { _ in
      image.draw(in: CGRect(origin: .zero, size: size))
    }
    let path = directory.appendingPathComponent("\(device)-\(name).png")
    XCTAssertNoThrow(try png.write(to: path, options: .atomic))
  }
}
