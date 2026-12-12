import AtlasCore
import SwiftUI

/// The index is shared across windows. Molecular geometry stays on disk until a reader opens a drug.
struct StudyLibraries {
    let atlas: Atlas
    let molecules: MoleculeLibrary
    let anatomy: AnatomyLibrary
    let research: ResearchLibrary
    let guide: GuideLibrary
    let kinetics: PharmacokineticsLibrary

    init(directory: URL) throws {
        atlas = try Atlas.load(directory: directory)
        molecules = try MoleculeLibrary(directory: directory)
        anatomy = try AnatomyLibrary(directory: directory, atlas: atlas)
        research = try ResearchLibrary(directory: directory, atlas: atlas)
        guide = try GuideLibrary(directory: directory, atlas: atlas)
        kinetics = try PharmacokineticsLibrary(directory: directory, atlas: atlas)
    }
}

@main
struct MechanismAtlasApp: App {
    private let catalog: Result<StudyLibraries, Error> = Result {
        guard let directory = Bundle.main.url(forResource: "Content", withExtension: nil) else {
            throw AtlasError("The bundled edition is missing.")
        }
        return try StudyLibraries(directory: directory)
    }

    var body: some Scene {
        WindowGroup {
            switch catalog {
            case .success(let libraries):
                LibraryView(libraries: libraries)
                    #if os(macOS) && DEBUG
                    // Exercise a desktop-width layout on the left of the test
                    // Space. Floating desktop controls can otherwise obscure the
                    // study navigator and invalidate the contrast measurements.
                    .frame(maxWidth: ProcessInfo.processInfo.environment["ATLAS_TEST_WINDOW"] == "1" ? 1200 : .infinity)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.atlasPaper)
                    .task {
                        // A separate full-screen Space isolates this test window from
                        // desktop widgets that XCTest otherwise mistakes for interruptions.
                        if ProcessInfo.processInfo.environment["ATLAS_TEST_WINDOW"] == "1" {
                            try? await Task.sleep(for: .milliseconds(500))
                            if let window = NSApp.windows.first(where: { $0.isVisible && $0.canBecomeMain }),
                               !window.styleMask.contains(.fullScreen) {
                                window.toggleFullScreen(nil)
                            }
                        }
                    }
                    #endif
            case .failure(let error):
                ContentUnavailableView("Unable to open this edition", systemImage: "book.closed",
                                       description: Text(error.localizedDescription))
            }
        }
        #if os(macOS)
        .defaultSize(width: 1060, height: 780)
        #endif
    }
}
