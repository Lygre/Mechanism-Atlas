import XCTest

/// Run the same evidence-reading journey on macOS, iPad and iPhone. The UI uses
/// only bundled content, so the test needs no API credentials or network service.
final class AtlasJourneyTests: XCTestCase {
    @MainActor
    func testFollowAConnectionAndCompareAcrossCollections() throws {
        let app = XCUIApplication()
        #if os(iOS)
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL"]
        #endif
        app.launch()
        let opioids = app.buttons["collection-Opioids"]
        XCTAssertTrue(opioids.waitForExistence(timeout: 15), app.debugDescription)
        try app.performAccessibilityAudit(for: [.contrast, .trait, .sufficientElementDescription])
        let library = XCTAttachment(screenshot: app.screenshot())
        library.name = "Collection library"
        library.lifetime = .keepAlways
        add(library)
        opioids.clickOrTap()
        let left = app.buttons["select-left"]
        XCTAssertTrue(left.waitForExistence(timeout: 8))
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "edge-")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        let trace = XCTAttachment(screenshot: app.screenshot())
        trace.name = "Paired evidence trace"
        trace.lifetime = .keepAlways
        add(trace)
        first.clickOrTap()
        XCTAssertTrue(app.staticTexts["Study findings"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", "What was measured")).firstMatch.exists)
        app.buttons["close-reader"].clickOrTap()
        app.buttons["select-right"].clickOrTap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        search.clickOrTap()
        search.typeText("esketamine")
        let option = app.buttons["choose-esketamine"]
        XCTAssertTrue(option.waitForExistence(timeout: 6))
        option.clickOrTap()
        let right = app.buttons["select-right"]
        XCTAssertTrue(right.waitForExistence(timeout: 8))
        XCTAssertTrue(right.label.localizedCaseInsensitiveContains("esketamine"))
        app.buttons["swap-pair"].clickOrTap()
        XCTAssertTrue(left.label.localizedCaseInsensitiveContains("esketamine"))
    }

    @MainActor
    func testResearchAliasAndAccessibleNodeNavigation() throws {
        let app = XCUIApplication()
        #if os(iOS)
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        #endif
        app.launch()
        app.buttons["library-search"].clickOrTap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.clickOrTap()
        field.typeText("MK-801")
        let probe = app.buttons["choose-dizocilpine"]
        XCTAssertTrue(probe.waitForExistence(timeout: 5))
        probe.clickOrTap()
        XCTAssertTrue(app.buttons["select-left"].waitForExistence(timeout: 8))
        let node = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "node-")).firstMatch
        XCTAssertTrue(node.waitForExistence(timeout: 8))
        node.clickOrTap()
        XCTAssertTrue(app.staticTexts["Documented connections"].waitForExistence(timeout: 5))
        app.buttons["close-reader"].clickOrTap()
        XCTAssertTrue(app.buttons["select-left"].label.localizedCaseInsensitiveContains("dizocilpine"))
    }

}

private extension XCUIElement {
    func clickOrTap() {
        #if os(macOS)
        click()
        #else
        tap()
        #endif
    }
}
