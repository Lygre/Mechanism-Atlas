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
        XCTAssertTrue(app.buttons["topic-anatomy"].waitForExistence(timeout: 8))
        app.buttons["topic-pathway"].clickOrTap()
        XCTAssertTrue(app.buttons["pathway-play"].waitForExistence(timeout: 8))
        capture("New ingredient pathway", app: app)
    }

    @MainActor
    func testFollowAConnectionAndReadEvidence() throws {
        let app = XCUIApplication()
        #if os(iOS)
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL"]
        #endif
        launch(app)
        let opioids = app.buttons["browse-Opioids"]
        XCTAssertTrue(opioids.waitForExistence(timeout: 15), app.debugDescription)
        capture("Collection library", app: app)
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
        opioids.clickOrTap()
        search("morphine", choose: "choose-morphine", app: app)
        app.buttons["topic-pathway"].clickOrTap()
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "edge-")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        capture("Study evidence trace", app: app)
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
        XCTAssertTrue(first.waitForExistence(timeout: 6))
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
        XCTAssertTrue(app.buttons["topic-anatomy"].waitForExistence(timeout: 8))
        app.buttons["topic-pathway"].clickOrTap()
        let node = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "node-")).firstMatch
        XCTAssertTrue(node.waitForExistence(timeout: 8))
        node.clickOrTap()
        XCTAssertTrue(app.staticTexts["Documented connections"].waitForExistence(timeout: 5))
        app.buttons["close-reader"].clickOrTap()
        XCTAssertTrue(node.waitForExistence(timeout: 5))
    }

    @MainActor
    func testMoleculeControlsAndSelection() throws {
        let app = XCUIApplication()
        launch(app)
        openLibrarySearch(app)
        let search = app.searchFields.firstMatch
        search.clickOrTap()
        search.typeText("morphine")
        app.buttons["choose-morphine"].clickOrTap()
        app.buttons["topic-molecule"].clickOrTap()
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
        let feature = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "molecule-feature-")).firstMatch
        XCTAssertTrue(feature.waitForExistence(timeout: 5))
        app.buttons["molecule-2d"].clickOrTap()
        XCTAssertTrue(feature.waitForExistence(timeout: 5))
        capture("Atom in a substructure", app: app)
        let panel = app.buttons["molecule-inspector-toggle"]
        panel.clickOrTap()
        XCTAssertFalse(atomPicker.exists)
        panel.clickOrTap()
        app.buttons["molecule-3d"].clickOrTap()
        XCTAssertTrue(app.staticTexts["Formal charge 0"].waitForExistence(timeout: 5))
        #if os(macOS)
        app.typeKey("[", modifierFlags: .command)
        #else
        app.navigationBars.buttons.element(boundBy: 0).tap()
        #endif
        XCTAssertTrue(molecule.waitForExistence(timeout: 5))
    }

    @MainActor
    func testHumanTimeCourse() throws {
        let app = XCUIApplication()
        launch(app)
        openLibrarySearch(app)
        search("caffeine", choose: "choose-caffeine", app: app)
        app.buttons["topic-kinetics"].clickOrTap()
        XCTAssertTrue(app.descendants(matching: .any)["kinetics-chart"].firstMatch.waitForExistence(timeout: 8))
        capture("Pharmacokinetics", app: app)
    }

    @MainActor
    func testEvidenceGapAndMeasuredLocations() throws {
        let app = XCUIApplication()
        launch(app)
        openLibrarySearch(app)
        search("DAMGO", choose: "choose-damgo", app: app)
        XCTAssertTrue(app.descendants(matching: .any)["human-gap"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.descendants(matching: .any)["target-focus"].firstMatch.waitForExistence(timeout: 8))
        capture("Measured target locations", app: app)
        app.buttons["topic-evidence"].clickOrTap()
        XCTAssertTrue(app.descendants(matching: .any)["research-coverage"].firstMatch.waitForExistence(timeout: 8))
        app.buttons["topic-kinetics"].clickOrTap()
        XCTAssertTrue(app.descendants(matching: .any)["kinetics-gap"].firstMatch.waitForExistence(timeout: 8))
    }

    @MainActor
    func testOpenGuideTarget() throws {
        let app = XCUIApplication()
        launch(app)
        let targets = app.buttons["library-targets"]
        XCTAssertTrue(targets.waitForExistence(timeout: 15))
        targets.clickOrTap()
        search("ADRB1", choose: "guide-28", app: app)
        search("salbutamol", choose: "choose-albuterol", app: app)
        XCTAssertTrue(app.buttons["map-lung"].waitForExistence(timeout: 8))
        app.buttons["topic-pathway"].clickOrTap()
        XCTAssertTrue(app.descendants(matching: .any)["guide-interactions"].firstMatch.waitForExistence(timeout: 8))
        capture("Cited assay", app: app)
    }

    @MainActor
    func testOpenFromTarget() throws {
        let app = XCUIApplication()
        launch(app)
        let targets = app.buttons["library-targets"]
        XCTAssertTrue(targets.waitForExistence(timeout: 15))
        targets.clickOrTap()
        search("ADRB2", choose: "target-aut-beta2", app: app)
        search("salbutamol", choose: "choose-albuterol", app: app)
        XCTAssertTrue(app.descendants(matching: .any)["target-focus"].firstMatch.waitForExistence(timeout: 8))
        app.buttons["topic-pathway"].clickOrTap()
        XCTAssertTrue(app.buttons["edge-aut-albuterol-target-beta2"].waitForExistence(timeout: 8))
    }

    @MainActor
    func testBodySystemAndIndependentPathway() throws {
        let app = XCUIApplication()
        launch(app)
        let systems = app.buttons["library-systems"]
        XCTAssertTrue(systems.waitForExistence(timeout: 15))
        systems.clickOrTap()
        search("heart", choose: "region-heart", app: app)
        search("propranolol", choose: "choose-propranolol", app: app)
        XCTAssertTrue(app.buttons["map-heart"].waitForExistence(timeout: 8))
        app.buttons["topic-pathway"].clickOrTap()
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
        app.buttons["stage-Clinical observation"].clickOrTap()
        let cardiac = app.buttons["pathway-organ-heart"]
        XCTAssertTrue(cardiac.waitForExistence(timeout: 8))
        cardiac.clickOrTap()
        XCTAssertTrue(app.buttons["map-heart"].waitForExistence(timeout: 8))
        capture("Heart findings", app: app)
        app.buttons["organ-focus"].clickOrTap()
        // Both views can coexist in the accessibility tree during the crossfade.
        let detail = app.descendants(matching: .any)["organ-closeup"].firstMatch
        XCTAssertTrue(detail.waitForExistence(timeout: 5))
        XCTAssertTrue(detail.readableText.localizedCaseInsensitiveContains("Heart"), detail.readableText)
        capture("Focused organ", app: app)
        app.buttons["organ-focus"].clickOrTap()
        XCTAssertTrue(app.buttons["map-heart"].waitForExistence(timeout: 8))
    }

    @MainActor
    private func search(_ query: String, choose: String, app: XCUIApplication) {
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.clickOrTap()
        field.typeText(query)
        let result = app.buttons[choose]
        XCTAssertTrue(result.waitForExistence(timeout: 8))
        result.clickOrTap()
    }

    @MainActor
    private func openLibrarySearch(_ app: XCUIApplication) {
        let library = app.buttons["library-search"]
        XCTAssertTrue(library.waitForExistence(timeout: 15))
        library.clickOrTap()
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
