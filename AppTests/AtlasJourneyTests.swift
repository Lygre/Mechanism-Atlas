import XCTest
#if os(macOS)
import AppKit
#endif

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
        search("morphine", choose: "choose-morphine", app: app)
        let topic = app.buttons["topic-molecule"]
        XCTAssertTrue(topic.waitForExistence(timeout: 8))
        topic.clickOrTap()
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
        app.buttons["molecule-back"].tap()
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
        XCTAssertTrue(app.buttons["guide-row-3564"].waitForExistence(timeout: 8))
        XCTAssertTrue(element("guide-reference-3564-20590599", in: app).exists)
        XCTAssertFalse(app.buttons["map-lung"].exists)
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
    func testAtlasGuideSearchAndResume() throws {
        let app = XCUIApplication()
        let start = ContinuousClock.now
        launch(app)
        let entry = app.buttons["atlas-search"]
        XCTAssertTrue(entry.waitForExistence(timeout: 15))
        print("Process launch to Search Atlas in XCTest: \(start.duration(to: .now))")
        entry.clickOrTap()
        search("ADRB1", choose: "result-guide-28", app: app)
        search("salbutamol", choose: "choose-albuterol", app: app)
        let assay = app.buttons["guide-row-3564"]
        XCTAssertTrue(assay.waitForExistence(timeout: 8))
        assay.clickOrTap()
        let star = app.buttons["favorite-albuterol"].firstMatch
        star.clickOrTap()
        app.buttons["topic-anatomy"].clickOrTap()
        XCTAssertTrue(app.buttons["map-lung"].waitForExistence(timeout: 8))
        app.buttons["topic-pathway"].clickOrTap()
        assertSelected(assay)
        capture("Selected Guide assay", app: app)
        app.terminate()
        launch(app)
        resume(app)
        assertSelected(assay)
        XCTAssertTrue(star.label.contains("Remove") || star.value as? String == "Saved", star.debugDescription)
        back(app)
        let favorites = app.buttons["library-favorites"]
        XCTAssertTrue(favorites.waitForExistence(timeout: 6))
        favorites.clickOrTap()
        let row = app.buttons["choose-albuterol"]
        XCTAssertTrue(row.waitForExistence(timeout: 6))
        app.buttons["favorite-albuterol"].firstMatch.clickOrTap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testClaimSearchAndBack() throws {
        let app = XCUIApplication()
        #if os(iOS)
        app.launchArguments += ["-AppleInterfaceStyle", "Dark"]
        #endif
        launch(app)
        let entry = app.buttons["atlas-search"]
        XCTAssertTrue(entry.waitForExistence(timeout: 15))
        entry.clickOrTap()
        let id = "aut-propranolol-atrial-camp"
        let result = "result-claim-propranolol-" + id
        search(id, choose: result, app: app)
        XCTAssertTrue(element("reader-claim-" + id, in: app).waitForExistence(timeout: 8))
        XCTAssertTrue(element("source-aut-pm2886923", in: app).exists)
        capture("Claim and source", app: app)
        app.buttons["close-reader"].clickOrTap()
        XCTAssertTrue(app.buttons["continue-reader"].waitForExistence(timeout: 6))
        back(app)
        XCTAssertTrue(app.buttons[result].waitForExistence(timeout: 8))
        XCTAssertEqual(app.searchFields.firstMatch.value as? String, id)
    }

    #if os(iOS)
    @MainActor
    func testLargeTypeFilterControls() {
        let app = XCUIApplication()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        launch(app)
        openLibrarySearch(app)
        let button = app.buttons["coverage-filters"]
        let total = element("scope-total", in: app)
        XCTAssertTrue(button.waitForExistence(timeout: 8))
        XCTAssertTrue(total.waitForExistence(timeout: 8))
        XCTAssertGreaterThanOrEqual(total.frame.minY, button.frame.maxY)
        capture("Large text filters", app: app)
        button.tap()
        XCTAssertTrue(app.buttons["filters-done"].waitForExistence(timeout: 6))
        app.buttons["filters-done"].tap()
        XCTAssertTrue(button.waitForExistence(timeout: 6))
    }
    #endif

    @MainActor
    func testCoverageIntersectionAndReset() throws {
        let app = XCUIApplication()
        launch(app)
        openLibrarySearch(app)
        let filters = app.buttons["coverage-filters"]
        XCTAssertTrue(filters.waitForExistence(timeout: 8))
        filters.clickOrTap()
        for flag in ["guide", "organLesson", "fullADME"] {
            let toggle = element("filter-" + flag, in: app)
            XCTAssertTrue(toggle.waitForExistence(timeout: 5))
            #if os(iOS)
            // SwiftUI can expose both the full row and its trailing UISwitch
            // as switches. A tap in the middle of the row misses the control.
            let control = toggle.switches.firstMatch
            let actualSwitch = control.exists ? control : toggle
            actualSwitch.tap()
            XCTAssertEqual(actualSwitch.value as? String, "1", toggle.debugDescription)
            #else
            toggle.clickOrTap()
            #endif
        }
        app.buttons["filters-done"].clickOrTap()
        // The count stays mounted while asynchronous filtering shows “Updating…”.
        // Wait for the final value on both platforms before capturing the list.
        func showsTotal(_ expected: String) -> Bool {
            let predicate = NSPredicate(format: "identifier == 'scope-total' AND (label == %@ OR value == %@)",
                                        expected, expected)
            return app.descendants(matching: .any).matching(predicate).firstMatch.waitForExistence(timeout: 8)
        }
        XCTAssertTrue(showsTotal("34 substances"))
        capture("Filtered drugs", app: app)
        app.buttons["clear-filters"].firstMatch.clickOrTap()
        XCTAssertTrue(showsTotal("990 substances"))
    }

    @MainActor
    func testRestoreMeasuredSample() throws {
        let app = XCUIApplication()
        launch(app)
        openLibrarySearch(app)
        search("caffeine", choose: "choose-caffeine", app: app)
        app.buttons["topic-kinetics"].clickOrTap()
        let sample = app.buttons["kinetics-sample-60"]
        XCTAssertTrue(sample.waitForExistence(timeout: 6))
        sample.clickOrTap()
        app.buttons["topic-evidence"].clickOrTap()
        app.buttons["topic-kinetics"].clickOrTap()
        assertSelected(sample)
        app.terminate()
        launch(app)
        resume(app)
        assertSelected(sample)
        XCTAssertTrue(element("kinetics-profile-caffeine/volkow-2015", in: app).exists)
        capture("Restored concentration sample", app: app)
        element("kinetics-study", in: app).clickOrTap()
        let other = "Caffeine citrate oral solution"
        #if os(macOS)
        let option = app.menuItems.matching(NSPredicate(format: "title BEGINSWITH %@ OR label BEGINSWITH %@", other, other)).firstMatch
        #else
        let option = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", other)).firstMatch
        #endif
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.clickOrTap()
        XCTAssertTrue(sample.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testRestoreOrganPathwayAndReader() throws {
        let app = XCUIApplication()
        launch(app)
        openLibrarySearch(app)
        search("propranolol", choose: "choose-propranolol", app: app)
        app.buttons["topic-pathway"].clickOrTap()
        app.buttons["stage-Clinical observation"].clickOrTap()
        app.buttons["pathway-organ-heart"].clickOrTap()
        app.buttons["organ-focus"].clickOrTap()
        let detail = element("organ-closeup", in: app)
        XCTAssertTrue(detail.waitForExistence(timeout: 6))
        app.buttons["topic-pathway"].clickOrTap()
        app.buttons["stage-Signaling"].clickOrTap()
        let id = "aut-propranolol-atrial-camp"
        let edge = app.buttons["edge-" + id]
        XCTAssertTrue(edge.waitForExistence(timeout: 6))
        edge.clickOrTap()
        let claim = element("reader-claim-" + id, in: app)
        XCTAssertTrue(claim.waitForExistence(timeout: 6))

        // One resume must restore the frontmost page and both underlying topics.
        app.terminate()
        launch(app)
        resume(app)
        XCTAssertTrue(claim.waitForExistence(timeout: 8))
        XCTAssertTrue(element("source-aut-pm2886923", in: app).exists)
        app.buttons["close-reader"].clickOrTap()
        XCTAssertTrue(edge.waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["pathway-play"].label.contains("Pause"))
        app.buttons["topic-anatomy"].clickOrTap()
        XCTAssertTrue(detail.waitForExistence(timeout: 6))
        XCTAssertTrue(detail.readableText.localizedCaseInsensitiveContains("Heart"), detail.readableText)
    }

    @MainActor
    func testStudyLinksAndInvalidSelection() async throws {
        let app = XCUIApplication()
        configureLibrary(app)
        let base = "mechanismatlas://v1/drug/"
        let guide = try XCTUnwrap(URL(string: base + "albuterol/guide?target=28&row=3564"))
        let claim = try XCTUnwrap(URL(string: base + "propranolol/claim?id=aut-propranolol-atrial-camp"))
        let wrongDrug = try XCTUnwrap(URL(string: base + "caffeine/claim?id=aut-propranolol-atrial-camp"))
        app.terminate()
        app.open(claim)
        XCTAssertTrue(app.buttons["close-reader"].firstMatch.waitForExistence(timeout: 15))
        try await deliver(guide)
        XCTAssertTrue(app.buttons["close-reader"].firstMatch.waitForNonExistence(timeout: 8))
        let row = app.buttons["guide-row-3564"].firstMatch
        assertSelected(row)
        try await deliver(wrongDrug)
        app.activate()
        let dismiss = app.buttons["dismiss-link-error"].firstMatch
        XCTAssertTrue(dismiss.waitForExistence(timeout: 6))
        dismiss.clickOrTap()
        assertSelected(row)
        app.buttons["topic-anatomy"].firstMatch.clickOrTap()
        try await deliver(guide)
        assertSelected(row)
    }

    @MainActor
    private func deliver(_ url: URL) async throws {
        #if os(macOS)
        // XCUIApplication.open launches a separate Mac process each time.
        // Deliver subsequent URLs to the running build beside this test runner.
        let bundle = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Mechanism Atlas.app")
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = false
        _ = try await NSWorkspace.shared.open([url], withApplicationAt: bundle, configuration: configuration)
        #else
        // Use the system handler so this tests delivery to the running scene
        // and the registration of the scheme in the installed app.
        XCUIDevice.shared.system.open(url)
        #endif
    }

    @MainActor
    func testAnnotatedGroupSearchAndResume() throws {
        let app = XCUIApplication()
        launch(app)
        let entry = app.buttons["atlas-search"]
        XCTAssertTrue(entry.waitForExistence(timeout: 15))
        entry.clickOrTap()
        let group = "aryloxypropanolamine"
        search(group, choose: "result-group-" + group, app: app)
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        field.clickOrTap()
        field.typeText("metoprolol")
        let occurrence = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@",
                                                           "choose-metoprolol/" + group + ".")).firstMatch
        XCTAssertTrue(occurrence.waitForExistence(timeout: 8))
        occurrence.clickOrTap()
        let feature = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@",
                                                        "molecule-feature-" + group + "-")).firstMatch
        assertSelected(feature)
        app.buttons["molecule-2d"].clickOrTap()
        capture("Highlighted annotation", app: app)
        app.terminate()
        launch(app)
        resume(app)
        assertSelected(feature)
        assertSelected(app.buttons["molecule-2d"])
    }

    @MainActor
    func testProcessLaunchToResponsiveFrame() {
        let app = XCUIApplication()
        configureLibrary(app)
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        // The first frame may show the loading indicator. The Guide journey
        // separately measures the time through a searchable Library in XCTest.
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)], options: options) {
            app.launch()
        }
    }

    #if os(macOS)
    @MainActor
    func testSharedFavoritesDoNotNavigateAnotherWindow() throws {
        let app = XCUIApplication()
        // Use two regular windows in one Space for this journey.
        app.launchEnvironment["ATLAS_TEST_LIBRARY"] = UUID().uuidString
        app.launch()
        app.activate()
        if !app.windows.firstMatch.waitForExistence(timeout: 3) {
            app.typeKey("n", modifierFlags: .command)
        }
        openLibrarySearch(app)
        search("salbutamol", choose: "choose-albuterol", app: app)
        let first = app.windows.containing(.button, identifier: "topic-anatomy").firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        first.buttons["favorite-albuterol"].click()
        app.typeKey("n", modifierFlags: .command)
        let second = app.buttons["library-favorites"].firstMatch
        XCTAssertTrue(second.waitForExistence(timeout: 8))
        second.click()
        let directory = app.windows.containing(.button, identifier: "choose-albuterol").firstMatch
        XCTAssertTrue(directory.waitForExistence(timeout: 8))
        directory.buttons["favorite-albuterol"].click()
        XCTAssertTrue(directory.waitForNonExistence(timeout: 5))
        XCTAssertTrue(first.buttons["topic-anatomy"].exists)
        XCTAssertEqual(first.buttons["favorite-albuterol"].value as? String, "Unsaved")
    }
    #endif

    @MainActor
    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @MainActor
    private func assertSelected(_ button: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(button.waitForExistence(timeout: 10), file: file, line: line)
        XCTAssertTrue(button.isSelected || button.value as? String == "Selected", button.debugDescription,
                      file: file, line: line)
    }

    @MainActor
    private func resume(_ app: XCUIApplication) {
        let resume = app.buttons["resume-study"]
        XCTAssertTrue(resume.waitForExistence(timeout: 15))
        resume.clickOrTap()
    }

    @MainActor
    private func back(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("[", modifierFlags: .command)
        #else
        app.navigationBars.buttons.element(boundBy: 0).tap()
        #endif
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
    private func configureLibrary(_ app: XCUIApplication) {
        if app.launchEnvironment["ATLAS_TEST_LIBRARY"] == nil {
            app.launchEnvironment["ATLAS_TEST_LIBRARY"] = UUID().uuidString
        }
        #if os(iOS)
        // Baseline journeys use standard text regardless of the simulator's
        // previous settings. Dedicated accessibility journeys set larger sizes.
        if !app.launchArguments.contains("-UIPreferredContentSizeCategoryName") {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL"]
        }
        #endif
    }

    @MainActor
    private func launch(_ app: XCUIApplication) {
        configureLibrary(app)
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
