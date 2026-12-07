import XCTest

class UITests: XCTestCase {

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
  override func tearDown() async throws {
    XCUIDevice.shared.orientation = .portrait
  }

  @MainActor
  func testFavoriteCanteen() throws {
    app.launch()

    app.navigate(to: .settings)
    let favoriteCanteens = app.staticTexts["Favorite Canteens"]
    XCTAssertFalse(favoriteCanteens.exists)

    app.navigate(to: .menu)
    let alteMensa = app.staticTexts["Alte Mensa"]
    alteMensa.tap()
    app.favoriteCanteen()

    app.navigate(to: .settings)
    XCTAssertTrue(favoriteCanteens.exists)
  }

  @MainActor
  func testWeekOverview() {
    app.launchEnvironment["favoriteCanteens"] = "Alte Mensa,Mensa Siedepunkt"
    app.launch()

    let weekRow = app.buttons["canteens.week-overview"]
    XCTAssertTrue(weekRow.waitForExistence(timeout: 5))
    weekRow.tap()
    let gyros = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Gyros'")).firstMatch
    XCTAssertTrue(gyros.waitForExistence(timeout: 10))

    // A meal card opens the meal.
    gyros.tap()
    XCTAssertTrue(app.descendants(matching: .any)["meal-detail"].waitForExistence(timeout: 5))
    app.closeMeal()

    // A canteen's or day's header opens the canteen's menu for that day. Landscape lays the
    // overview out by canteen where it has the room.
    XCUIDevice.shared.orientation = .landscapeLeft
    let menuLink = app.buttons.matching(identifier: "week-overview.menu").firstMatch
    XCTAssertTrue(menuLink.waitForExistence(timeout: 5))
    menuLink.tap()
    XCTAssertTrue(app.collectionViews["meal-list"].waitForExistence(timeout: 5))
  }

  @MainActor
  func testDayPickerSwitchesDays() {
    app.launch()
    app.openCanteen("Alte Mensa")
    XCTAssertTrue(app.collectionViews["meal-list"].waitForExistence(timeout: 5))

    app.selectDate(.tomorrow)
    XCTAssertTrue(app.segmentedControls.buttons["Tomorrow"].isSelected)
    XCTAssertTrue(app.collectionViews["meal-list"].waitForExistence(timeout: 5))
  }

  @MainActor
  func testShowAutoloadTransactions() {
    app.launch()

    app.navigate(to: .emeal)
    let autoloadHint = app.buttons["Autoload Information"]
    XCTAssertTrue(autoloadHint.exists)

    app.navigate(to: .settings)
    app.typeCardnumber("appledemo")
    app.typePassword("appledemo")

    app.navigate(to: .emeal)
    XCTAssertFalse(autoloadHint.exists)
    XCTAssertTrue(
      app.collectionViews.matching(identifier: "transaction-list").firstMatch
        .waitForExistence(timeout: 10))
  }

  @MainActor
  func testMealPhotoViewer() {
    app.launch()
    app.openCanteen("Alte Mensa")
    app.selectMeal(0)

    let photoButton = app.scrollViews["meal-detail"].buttons.firstMatch
    let viewer = app.descendants(matching: .any)["meal-photo-viewer"]
    let closeButton = app.buttons["photo-viewer.close"]
    let window = app.windows.firstMatch

    // The close button closes it.
    photoButton.tap()
    XCTAssertTrue(viewer.waitForExistence(timeout: 5))
    XCTAssertTrue(closeButton.exists)
    XCTAssertEqual(viewer.frame, window.frame, "Viewer should cover the whole screen")
    closeButton.tap()
    XCTAssertTrue(viewer.waitForNonExistence(timeout: 5))

    // While zoomed in, a swipe pans instead of closing.
    photoButton.tap()
    XCTAssertTrue(viewer.waitForExistence(timeout: 5))
    viewer.pinch(withScale: 3, velocity: 3)
    viewer.swipeDown()
    XCTAssertFalse(viewer.waitForNonExistence(timeout: 2), "Swiping a zoomed photo should pan it")

    // A double tap zooms back out, then a swipe closes it.
    viewer.doubleTap()
    viewer.swipeDown(velocity: .fast)
    XCTAssertTrue(viewer.waitForNonExistence(timeout: 5))

    // It covers the screen in landscape too.
    XCUIDevice.shared.orientation = .landscapeLeft
    photoButton.tap()
    XCTAssertTrue(viewer.waitForExistence(timeout: 5))
    XCTAssertEqual(viewer.frame, window.frame, "Viewer should cover the whole screen")
    closeButton.tap()
    XCTAssertTrue(viewer.waitForNonExistence(timeout: 5))
  }

  @MainActor
  func testOnboardingCanBeSkipped() {
    app.launchArguments.append("--show-onboarding")
    app.launch()

    let skip = app.buttons["onboarding.skip"]
    XCTAssertTrue(skip.waitForExistence(timeout: 5))
    skip.tap()
    XCTAssertTrue(skip.waitForNonExistence(timeout: 5))
  }
}
