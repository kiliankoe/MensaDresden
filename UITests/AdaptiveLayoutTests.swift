import XCTest

/// Covers the Menu tab's split layout. Tests that depend on the horizontal size class
/// skip themselves on devices where they don't apply, e.g. a compact iPhone or an open iPhone Duo.
class AdaptiveLayoutTests: XCTestCase {

  var app: XCUIApplication!

  @MainActor
  override func setUp() async throws {
    continueAfterFailure = false

    app = XCUIApplication()
    app.launchArguments.append("--uitesting")
    app.launchEnvironment["MENSA_DATA_MODE"] = "fixtures"
    // Assertions and the tab title fallback match English labels, whatever the scheme's test language.
    app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
  }

  @MainActor
  private var placeholder: XCUIElement {
    app.descendants(matching: .any)["canteens.placeholder"]
  }

  @MainActor
  private func requireSizeClass(_ sizeClass: XCUIElement.SizeClass) throws {
    if app.windowSizeClass != sizeClass {
      throw XCTSkip(
        "Requires horizontal size class \(sizeClass.rawValue), device has \(app.windowSizeClass.rawValue)"
      )
    }
  }

  /// The meal list's navigation title is assumed to be the canteen name.
  @MainActor
  private func assertShowsMeals(
    of canteen: String, file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(
      app.dayPicker.waitForExistence(timeout: 10), "Meal list not shown", file: file, line: line)
    XCTAssertTrue(
      app.navigationBars[canteen].waitForExistence(timeout: 5), "Meal list of \(canteen) not shown",
      file: file, line: line)
  }

  @MainActor
  func testRegularWidthShowsPlaceholderUntilCanteenIsPicked() throws {
    app.launch()
    try requireSizeClass(.regular)

    XCTAssertTrue(app.canteenRow("Alte Mensa").waitForExistence(timeout: 10))
    XCTAssertTrue(placeholder.waitForExistence(timeout: 5))
    XCTAssertFalse(app.dayPicker.exists)

    app.openCanteen("Alte Mensa")
    assertShowsMeals(of: "Alte Mensa")
    XCTAssertFalse(placeholder.exists)
  }

  @MainActor
  private var mealDetail: XCUIElement {
    app.descendants(matching: .any)["meal-detail"]
  }

  @MainActor
  func testRegularWidthOpensAndClosesMeal() throws {
    app.launch()
    try requireSizeClass(.regular)

    app.openCanteen("Alte Mensa")
    assertShowsMeals(of: "Alte Mensa")

    app.selectMeal(0)
    XCTAssertTrue(mealDetail.waitForExistence(timeout: 5))
    // Screens that fit two columns keep the menu next to the meal, narrower ones show it alone.
    let fitsTwoColumns = app.windows.firstMatch.frame.width >= 700
    XCTAssertEqual(app.dayPicker.isHittable, fitsTwoColumns)

    app.closeMeal()
    XCTAssertTrue(mealDetail.waitForNonExistence(timeout: 5))
    XCTAssertTrue(app.dayPicker.isHittable, "Menu should show again")
  }

  @MainActor
  func testDeepLinkClosesOpenMeal() throws {
    app.launch()
    try requireSizeClass(.regular)

    app.openCanteen("Alte Mensa")
    assertShowsMeals(of: "Alte Mensa")
    app.selectMeal(0)
    XCTAssertTrue(mealDetail.waitForExistence(timeout: 5))

    app.openDeepLink("mensadresden://canteen/1")
    assertShowsMeals(of: "Neue Mensa")
    XCTAssertTrue(
      mealDetail.waitForNonExistence(timeout: 5), "Meal of the previous canteen should close")
  }

  @MainActor
  func testCompactWidthPushesAndPopsMealList() throws {
    app.launch()
    try requireSizeClass(.compact)

    let alteMensa = app.canteenRow("Alte Mensa")
    XCTAssertTrue(alteMensa.waitForExistence(timeout: 10))
    XCTAssertFalse(placeholder.exists)
    XCTAssertFalse(app.dayPicker.exists)

    app.openCanteen("Alte Mensa")
    assertShowsMeals(of: "Alte Mensa")
    XCTAssertFalse(alteMensa.isHittable, "Meal list should replace the canteen list")
    XCTAssertFalse(placeholder.exists)

    app.goBack()
    XCTAssertTrue(alteMensa.waitForExistence(timeout: 5))
    XCTAssertTrue(alteMensa.isHittable)
    XCTAssertFalse(app.dayPicker.exists)
    XCTAssertFalse(placeholder.exists)
  }

  @MainActor
  func testDeepLinkShowsCanteen() throws {
    app.launch()
    app.navigate(to: .settings)

    app.openDeepLink("mensadresden://canteen/4")
    assertShowsMeals(of: "Alte Mensa")
    XCTAssertTrue(app.tabButton(.menu).isSelected)

    app.openDeepLink("mensadresden://canteen/1")
    assertShowsMeals(of: "Neue Mensa")
    XCTAssertFalse(app.navigationBars["Alte Mensa"].exists)

  }

  @MainActor
  func testMealListToolbarIsReachable() throws {
    app.launch()

    app.openCanteen("Alte Mensa")
    assertShowsMeals(of: "Alte Mensa")

    XCTAssertTrue(app.buttons["meal-list.favorite"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["meal-list.favorite"].isHittable)

    let calendar = app.buttons["meal-list.calendar"]
    XCTAssertTrue(calendar.waitForExistence(timeout: 5))
    calendar.tap()
    XCTAssertTrue(
      app.descendants(matching: .any)["date-picker"].waitForExistence(timeout: 5),
      "Calendar should open the date picker")
  }
}
