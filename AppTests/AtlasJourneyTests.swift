import XCTest

/// Run the same evidence-reading journey on macOS, iPad and iPhone. The UI uses
/// only bundled content, so the test needs no API credentials or network service.
final class AtlasJourneyTests: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
    }

    @MainActor
    func testBrowseClassAndOpenNewIngredientByCode() throws {
        let app = XCUIApplication()
        launch(app)
        let browse = app.buttons["browse-Opioids"]
        XCTAssertTrue(browse.waitForExistence(timeout: 15))
        browse.clickOrTap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.clickOrTap()
        field.typeText("N02AB02")
        let ingredient = app.buttons["choose-meperidine"]
        XCTAssertTrue(ingredient.waitForExistence(timeout: 8))
        ingredient.clickOrTap()
        XCTAssertTrue(app.buttons["inspect-molecule-meperidine"].waitForExistence(timeout: 8))
        app.buttons["topic-pathway"].clickOrTap()
        XCTAssertTrue(app.buttons["pathway-play"].waitForExistence(timeout: 8))
        capture("New ingredient pathway", app: app)
    }

    @MainActor
    func testFollowAConnectionAndCompareAcrossCollections() throws {
        let app = XCUIApplication()
        #if os(iOS)
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL"]
        #endif
        launch(app)
        let opioids = app.buttons["collection-Opioids"]
        XCTAssertTrue(opioids.waitForExistence(timeout: 15), app.debugDescription)
        #if os(macOS)
        try app.performAccessibilityAudit(for: [.contrast, .sufficientElementDescription]) { issue in
            // AppKit supplies the titlebar and Touch Bar; their appearance and
            // accessible names belong to the operating system. Keep auditing app content.
            guard let element = issue.element else { return false }
            if element.elementType == .touchBar { return true }
            let window = app.windows.firstMatch.frame
            if element.elementType == .group, element.identifier.isEmpty, element.frame == window { return true }
            if element.elementType == .staticText,
               element.label == "Library" || (element.value as? String) == "Library",
               element.frame.maxY <= window.minY + 60 { return true }
            return false
        }
        #else
        try app.performAccessibilityAudit(for: [.contrast, .trait, .sufficientElementDescription])
        #endif
        capture("Collection library", app: app)
        opioids.clickOrTap()
        let left = app.buttons["select-left"]
        XCTAssertTrue(left.waitForExistence(timeout: 8))
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "edge-")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        capture("Paired evidence trace", app: app)
        first.clickOrTap()
        XCTAssertTrue(app.staticTexts["Study findings"].waitForExistence(timeout: 6))
        let measure = "What was measured"
        #if os(macOS)
        // AppKit can expose a SwiftUI combined text block in AXValue instead of AXLabel.
        let measurementText = NSPredicate(format: "label CONTAINS[c] %@ OR value CONTAINS[c] %@ OR title CONTAINS[c] %@",
                                          measure, measure, measure)
        #else
        let measurementText = NSPredicate(format: "label CONTAINS[c] %@", measure)
        #endif
        XCTAssertTrue(app.descendants(matching: .any).matching(measurementText).firstMatch.exists)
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
        launch(app)
        openLibrarySearch(app)
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.clickOrTap()
        field.typeText("MK-801")
        let probe = app.buttons["choose-dizocilpine"]
        XCTAssertTrue(probe.waitForExistence(timeout: 5))
        probe.clickOrTap()
        XCTAssertTrue(app.buttons["inspect-molecule-dizocilpine"].waitForExistence(timeout: 8))
        app.buttons["topic-pathway"].clickOrTap()
        let node = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "node-")).firstMatch
        XCTAssertTrue(node.waitForExistence(timeout: 8))
        node.clickOrTap()
        XCTAssertTrue(app.staticTexts["Documented connections"].waitForExistence(timeout: 5))
        app.buttons["close-reader"].clickOrTap()
        XCTAssertTrue(app.buttons["topic-pathway"].exists)
        XCTAssertTrue(app.buttons["inspector-compare"].exists)
    }

    @MainActor
    func testMoleculeAndLinkedBodyMaps() throws {
        let app = XCUIApplication()
        launch(app)
        openLibrarySearch(app)
        let search = app.searchFields.firstMatch
        search.clickOrTap()
        search.typeText("morphine")
        app.buttons["choose-morphine"].clickOrTap()
        let molecule = app.buttons["inspect-molecule-morphine"]
        XCTAssertTrue(molecule.waitForExistence(timeout: 8))
        molecule.clickOrTap()
        let rotate = app.buttons["Rotate right"]
        XCTAssertTrue(rotate.waitForExistence(timeout: 10))
        let angle = rotate.value as? String
        rotate.clickOrTap()
        XCTAssertNotEqual(rotate.value as? String, angle)
        let zoom = app.buttons["Zoom in"]
        let scale = zoom.value as? String
        zoom.clickOrTap()
        XCTAssertNotEqual(zoom.value as? String, scale)
        app.buttons["Reset view"].clickOrTap()
        XCTAssertEqual(zoom.value as? String, scale)
        capture("Molecular model", app: app)
        let atomPicker = app.descendants(matching: .any)["molecule-atom-picker"].firstMatch
        atomPicker.clickOrTap()
        // Source depositions can number equivalent atoms in a different order.
        let element = "Oxygen · atom "
        #if os(macOS)
        let atom = app.menuItems.matching(NSPredicate(format: "title BEGINSWITH %@ OR label BEGINSWITH %@", element, element)).firstMatch
        #else
        let atom = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", element)).firstMatch
        #endif
        XCTAssertTrue(atom.waitForExistence(timeout: 5))
        atom.clickOrTap()
        XCTAssertTrue(app.staticTexts["Formal charge 0"].waitForExistence(timeout: 5))
        app.buttons["close-molecule"].clickOrTap()

        app.buttons["inspector-compare"].clickOrTap()
        let field = app.searchFields.firstMatch
        field.clickOrTap()
        field.typeText("propranolol")
        app.buttons["choose-propranolol"].clickOrTap()
        let play = app.buttons["pathway-play"]
        XCTAssertTrue(play.waitForExistence(timeout: 8))
        play.clickOrTap()
        XCTAssertTrue(play.label.contains("Pause"))
        play.clickOrTap()
        let count = app.staticTexts["step-count"]
        let previous = count.readableText
        app.buttons["next-step"].clickOrTap()
        XCTAssertNotEqual(count.readableText, previous)
        app.buttons["stage-Signaling"].clickOrTap()
        #if os(macOS)
        // Native push buttons do not report a selected state. Check the signaling
        // finding a reader actually sees after choosing the stage.
        XCTAssertTrue(app.buttons["edge-aut-propranolol-atrial-camp"].waitForExistence(timeout: 5))
        #else
        XCTAssertTrue(app.buttons["stage-Signaling"].isSelected)
        #endif
        capture("Mechanism pathway", app: app)
        app.buttons["topic-anatomy"].clickOrTap()
        let hearts = app.buttons.matching(identifier: "map-heart")
        XCTAssertTrue(hearts.firstMatch.waitForExistence(timeout: 8))
        hearts.firstMatch.clickOrTap()
        capture("Linked body maps", app: app)
        XCTAssertEqual(hearts.count, 2)
        #if os(macOS)
        // Both monographs report bradycardia. Each selected heart map must expose
        // its own sourced finding, including after the pair changes sides.
        let finding = "Bradycardia"
        let cardiacFindings = app.staticTexts.matching(NSPredicate(format: "value == %@ OR label == %@", finding, finding))
        XCTAssertEqual(cardiacFindings.count, 2)
        #else
        XCTAssertTrue(hearts.element(boundBy: 0).isSelected)
        XCTAssertTrue(hearts.element(boundBy: 1).isSelected)
        #endif
        app.buttons["swap-pair"].clickOrTap()
        XCTAssertTrue(app.buttons["select-left"].label.localizedCaseInsensitiveContains("propranolol"))
        #if os(macOS)
        XCTAssertEqual(cardiacFindings.count, 2)
        #else
        XCTAssertTrue(hearts.firstMatch.isSelected)
        #endif
    }

    @MainActor
    private func openLibrarySearch(_ app: XCUIApplication) {
        #if os(macOS)
        let library = app.buttons["Explore a substance"]
        XCTAssertTrue(library.waitForExistence(timeout: 12), app.windows.firstMatch.debugDescription)
        library.clickOrTap()
        #else
        app.buttons["library-search"].clickOrTap()
        #endif
    }

    @MainActor
    private func launch(_ app: XCUIApplication) {
        #if os(macOS)
        app.launchEnvironment["ATLAS_TEST_WINDOW"] = "1"
        #endif
        app.launch()
        #if os(macOS)
        app.activate()
        app.typeKey(.escape, modifierFlags: [])
        if !app.windows.firstMatch.waitForExistence(timeout: 3) {
            // WindowGroup allows an active app with all document windows closed.
            app.typeKey("n", modifierFlags: .command)
            XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 8))
        }
        #endif
    }

    @MainActor
    private func capture(_ name: String, app: XCUIApplication) {
        #if os(macOS)
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        #else
        let attachment = XCTAttachment(screenshot: app.screenshot())
        #endif
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

private extension XCUIElement {
    /// SwiftUI static text puts its spoken text in AXValue on Mac and AXLabel on iOS.
    @MainActor var readableText: String {
        #if os(macOS)
        return [label, title, value as? String ?? ""].joined(separator: " ")
        #else
        return label
        #endif
    }

    @MainActor
    func clickOrTap() {
        #if os(macOS)
        click()
        #else
        tap()
        #endif
    }
}
