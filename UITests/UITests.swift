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

    let photoButton = app.scrollViews.firstMatch.buttons.firstMatch
    let viewer = app.descendants(matching: .any)["meal-photo-viewer"]
    let closeButton = app.buttons["Close"]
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
}
