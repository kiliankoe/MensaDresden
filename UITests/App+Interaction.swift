import Foundation
import XCTest

extension XCUIApplication {
    enum Tab: Int {
        case menu = 0
        case emeal = 1
        case news = 2
        case settings = 3

        var identifier: String {
            switch self {
            case .menu:
                return "tab.menu"
            case .emeal:
                return "tab.emeal"
            case .news:
                return "tab.newsfeed"
            case .settings:
                return "tab.settings"
            }
        }

        var title: String {
            switch self {
            case .menu:
                return "Menu"
            case .emeal:
                return "Emeal"
            case .news:
                return "News"
            case .settings:
                return "Settings"
            }
        }

    }

    /// The application element reports an unspecified size class, its window has the real one.
    var windowSizeClass: XCUIElement.SizeClass {
        self.windows.firstMatch.horizontalSizeClass
    }

    func tabButton(_ tab: Tab) -> XCUIElement {
        let byIdentifier = self.tabBars.buttons[tab.identifier]
        if byIdentifier.waitForExistence(timeout: 2) {
            return byIdentifier
        }
        // Tab bars on the side (iPhone Duo) drop the identifiers.
        return self.buttons.matching(NSPredicate(format: "label == %@", tab.title)).firstMatch
    }

    func navigate(to tab: Tab) {
        let tabBarButtonByIdentifier = self.tabBars.buttons[tab.identifier]
        if tabBarButtonByIdentifier.waitForExistence(timeout: 2) {
            tabBarButtonByIdentifier.tap()
            return
        }

        let tabBarButton = self.tabBars.buttons.element(boundBy: tab.rawValue)
        if tabBarButton.waitForExistence(timeout: 2) {
            tabBarButton.tap()
            return
        }

        let titleButtons = self.descendants(matching: .button)
            .matching(NSPredicate(format: "label == %@", tab.title))
        if let hittableTitleButton = titleButtons.allElementsBoundByIndex.first(where: { $0.isHittable }) {
            hittableTitleButton.tap()
            return
        }
        let firstTitleButton = titleButtons.firstMatch
        if firstTitleButton.waitForExistence(timeout: 2) {
            firstTitleButton.tap()
            return
        }

        let titleTexts = self.descendants(matching: .staticText)
            .matching(NSPredicate(format: "label == %@", tab.title))
        if let hittableTitleText = titleTexts.allElementsBoundByIndex.first(where: { $0.isHittable }) {
            hittableTitleText.tap()
            return
        }
        let firstTitleText = titleTexts.firstMatch
        if firstTitleText.waitForExistence(timeout: 2) {
            firstTitleText.tap()
            return
        }

        XCTFail("Could not navigate to tab '\(tab.title)'")
    }

    func goBack() {
        // Not the first navigation bar button: in a split view that belongs to the sidebar,
        // and vertical bars (iPhone Duo) aren't navigation bars.
        self.buttons["BackButton"].tap()
    }

    func scrollToTop() {
        XCUIApplication().coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.02)).tap()
    }

    func selectCanteen(_ idx: Int) {
        let tableCell = self.tables.children(matching: .cell).element(boundBy: idx)
        if tableCell.waitForExistence(timeout: 10) {
            tableCell.tap()
            return
        }

        let collectionCell = self.collectionViews.children(matching: .cell).element(boundBy: idx)
        if collectionCell.waitForExistence(timeout: 5) {
            collectionCell.tap()
            return
        }

        XCTFail("Could not find canteen cell at index \(idx)")
    }

    enum DateControl: Int {
        case today = 0
        case tomorrow = 1
    }

    func selectDate(_ date: DateControl) {
        self.segmentedControls.buttons.element(boundBy: date.rawValue).tap()
    }

    func selectMeal(_ idx: Int) {
        // Today's list comes first, the pager keeps tomorrow's list alongside it.
        let cell = self.collectionViews.matching(identifier: "meal-list").firstMatch
            .children(matching: .cell).element(boundBy: idx)
        if cell.waitForExistence(timeout: 10) {
            cell.tap()
            return
        }

        XCTFail("Could not find meal cell at index \(idx)")
    }

    func favoriteCanteen() {
        self.buttons["meal-list.favorite"].tap()
    }

    /// Row labels start with the canteen name, followed by its address.
    func canteenRow(_ name: String) -> XCUIElement {
        self.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    func openCanteen(_ name: String) {
        // The row's default tap point can land on its info button, which opens the website instead.
        canteenRow(name).coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
    }

    var dayPicker: XCUIElement {
        self.descendants(matching: .any)["meal-list.day-picker"]
    }

    @available(iOS 16.4, *)
    func openDeepLink(_ url: String) {
        self.open(URL(string: url)!)

        // iOS may ask for confirmation before opening the URL in the app.
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        if alert.waitForExistence(timeout: 3) {
            // The confirming button is the last one, the first is "Cancel".
            alert.buttons.element(boundBy: alert.buttons.count - 1).tap()
        }
    }

    func typeCardnumber(_ cardnumber: String) {
        let cardnumberField = self.textFields["Cardnumber"]
        cardnumberField.tap()
        cardnumberField.typeText("appledemo")
        cardnumberField.typeText("\n")
    }

    func typePassword(_ password: String) {
        let passwordField = self.secureTextFields["Password"]
        passwordField.tap()
        passwordField.typeText("appledemo")
        passwordField.typeText("\n")
    }
}
