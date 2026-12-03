import XCTest

/// Signs in against a local Catalyst and walks through the main screens, pausing at each
/// checkpoint so the screen can be captured from the host with `xcrun simctl io booted screenshot`.
///
/// Run with `mobile/ios/script/walkthrough` (it reads the OTP from the development database).
/// Without `TEST_RUNNER_WALKTHROUGH_DIR` the test is skipped.
final class WalkthroughTests: XCTestCase {
    private var dir: URL!
    private let app = XCUIApplication()

    override func setUpWithError() throws {
        guard let path = ProcessInfo.processInfo.environment["WALKTHROUGH_DIR"] else {
            throw XCTSkip("Set TEST_RUNNER_WALKTHROUGH_DIR to run the walkthrough.")
        }
        dir = URL(fileURLWithPath: path)
        continueAfterFailure = false
    }

    func testWalkthrough() throws {
        let email = ProcessInfo.processInfo.environment["WALKTHROUGH_EMAIL"] ?? "test@commutatus.com"
        app.launch()

        // Sign in (OTP).
        let emailField = app.webViews.textFields.matching(NSPredicate(format: "label == 'Email' OR placeholderValue == 'Enter your email'")).firstMatch
        let signedIn = app.webViews.staticTexts.matching(NSPredicate(format: "label CONTAINS 'found'")).firstMatch
        _ = emailField.waitForExistence(timeout: 30) || signedIn.waitForExistence(timeout: 5)
        if emailField.exists { try signIn(email: email, field: emailField) }
        try walk()
    }

    private func signIn(email: String, field emailField: XCUIElement) throws {
        checkpoint("01-sign-in")
        tapOnScreen(emailField)
        sleep(1)
        app.typeText(email + "\n")

        let otpField = app.webViews.textFields["One-time password"]
        if !otpField.waitForExistence(timeout: 8) {
            // Return doesn't always submit; press the button instead.
            try? app.debugDescription.write(to: dir.appendingPathComponent("01-sign-in-retry.txt"), atomically: true, encoding: .utf8)
            tapOnScreen(app.webViews.buttons["Continue"])
        }
        XCTAssertTrue(otpField.waitForExistence(timeout: 30))
        let otp = checkpoint("02-otp")
        tapOnScreen(otpField)
        sleep(1)
        app.typeText(otp + "\n")
        if app.webViews.buttons["Login"].waitForExistence(timeout: 5) {
            tapOnScreen(app.webViews.buttons["Login"])
        }
    }

    private func walk() throws {
        // Demo Forms index (cards). The tab bar only appears once the app has fetched the signed-in user's tabs.
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 30))
        app.tabBars.buttons["Demo Forms"].tap()
        XCTAssertTrue(app.webViews.links.element(boundBy: 0).waitForExistence(timeout: 30))
        sleep(2)
        checkpoint("03-index")

        // Show page: the record's id is the link in each card.
        let numericLinks = app.webViews.links.matching(NSPredicate(format: "label MATCHES '^[0-9]+$'"))
        XCTAssertTrue(numericLinks.firstMatch.waitForExistence(timeout: 10))
        // The first one on screen (pagination links are numeric too, further down).
        let recordLink = try XCTUnwrap(numericLinks.allElementsBoundByIndex
            .filter { $0.frame.minY > 120 && $0.frame.maxY < 780 }
            .min { $0.frame.minY < $1.frame.minY })
        tapOnScreen(recordLink)
        sleep(3)
        checkpoint("04-show")
        app.navigationBars.buttons.firstMatch.tap()
        sleep(2)

        // New form as a modal: at phone width "Add" lives in the header's actions menu.
        let actionsMenu = try XCTUnwrap(app.webViews.buttons.allElementsBoundByIndex
            .first { $0.frame.minY > 100 && $0.frame.maxY < 180 && $0.frame.minX > 300 })
        tapOnScreen(actionsMenu)
        let addLink = app.webViews.links.matching(NSPredicate(format: "label CONTAINS 'Add'")).firstMatch
        XCTAssertTrue(addLink.waitForExistence(timeout: 10))
        tapOnScreen(addLink)
        sleep(3)
        checkpoint("05-new-modal")
        if app.navigationBars.buttons["Done"].exists { app.navigationBars.buttons["Done"].tap() }
        sleep(1)

        // Other tabs: the first sidebar entries of feature-app's admin, and "More" for the rest of the sidebar.
        for (index, tab) in ["Constants", "Users", "More"].enumerated() {
            app.tabBars.buttons[tab].tap()
            sleep(4)
            checkpoint("0\(6 + index)-\(tab.lowercased().replacingOccurrences(of: " ", with: "-"))")
        }
        verifyMoreTabReturnsToMenu()
    }

    private func verifyMoreTabReturnsToMenu() {
        let logout = app.webViews.buttons["Logout"]
        XCTAssertTrue(logout.waitForExistence(timeout: 10))

        let menuLink = app.webViews.links["Constants"].firstMatch
        XCTAssertTrue(menuLink.waitForExistence(timeout: 10))
        tapOnScreen(menuLink)
        XCTAssertTrue(logout.waitForNonExistence(timeout: 10))

        app.tabBars.buttons["Users"].tap()
        sleep(2)
        app.tabBars.buttons["More"].tap()
        XCTAssertTrue(logout.waitForExistence(timeout: 10))
    }

    /// Taps the element's on-screen position. `XCUIElement.tap()` on web content can scroll the page
    /// first (web elements under the navigation bar count as hidden), moving the target.
    private func tapOnScreen(_ element: XCUIElement) {
        let frame = element.frame
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
    }

    /// Writes `<name>.ready`, then waits for the host to write `<name>.done` (its contents are returned).
    @discardableResult
    private func checkpoint(_ name: String) -> String {
        let ready = dir.appendingPathComponent("\(name).ready")
        let done = dir.appendingPathComponent("\(name).done")
        try? app.debugDescription.write(to: dir.appendingPathComponent("\(name).txt"), atomically: true, encoding: .utf8)
        FileManager.default.createFile(atPath: ready.path, contents: Data())
        let deadline = Date().addingTimeInterval(60)
        while Date() < deadline {
            if let contents = try? String(contentsOf: done, encoding: .utf8) {
                return contents.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
        XCTFail("Host didn't answer checkpoint \(name)")
        return ""
    }
}
