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

    app.openCanteen("Alte Mensa")
    Thread.sleep(forTimeInterval: 1)  // Make sure meals are loaded
    snapshot("01_Menu")

    app.selectMeal(1)
    snapshot("03_Meal")

    app.closeMeal()
    // In regular width the canteen list is already visible next to the menu.
    if app.windowSizeClass == .compact {
      app.goBack()
    }
    app.scrollToTop()
    Thread.sleep(forTimeInterval: 1)  // Let scrolling indicator disappear
    snapshot("04_Canteens")

    app.navigate(to: .emeal)
    snapshot("02_Emeal")
  }
}
