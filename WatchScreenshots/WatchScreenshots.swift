import XCTest

/// The watch app's App Store screenshots, taken by `fastlane ios screenshots_watch`.
class WatchScreenshots: XCTestCase {

  @MainActor
  func testTakeScreenshots() throws {
    continueAfterFailure = false

    let app = XCUIApplication()
    app.launchArguments.append("--uitesting")
    app.launchEnvironment = [
      "MENSA_DATA_MODE": "fixtures",
      "favoriteCanteens": "Alte Mensa,MiO - Mensa im Osten",
    ]
    setupSnapshot(app)
    app.launch()

    let canteen = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Alte Mensa"))
      .firstMatch
    XCTAssertTrue(canteen.waitForExistence(timeout: 10))
    snapshot("01_Canteens")
    canteen.tap()

    // The Gnocchipfanne, a vegan meal, as on the iPhone.
    let meal = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Gnocchipfanne"))
      .firstMatch
    XCTAssertTrue(meal.waitForExistence(timeout: 10))
    snapshot("02_Menu")

    for _ in 0..<20 where !meal.isHittable {
      XCUIDevice.shared.rotateDigitalCrown(delta: 0.1)
    }
    meal.tap()
    Thread.sleep(forTimeInterval: 1)  // Let the bundled meal photo load
    snapshot("03_Meal")
  }
}
