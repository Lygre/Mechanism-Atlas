import AtlasCore
import SwiftUI

/// The index is shared across windows. Molecular geometry stays on disk until a reader opens a drug.
final class StudyLibraries {
    let atlas: Atlas
    let molecules: MoleculeLibrary
    let anatomy: AnatomyLibrary
    let research: ResearchLibrary
    let guide: GuideLibrary
    let kinetics: PharmacokineticsLibrary

    let resolver: StudyResolver
    let index: Task<AtlasSearchIndex, Never>

    init(directory: URL) throws {
        atlas = try Atlas.load(directory: directory)
        molecules = try MoleculeLibrary(directory: directory)
        anatomy = try AnatomyLibrary(directory: directory, atlas: atlas)
        research = try ResearchLibrary(directory: directory, atlas: atlas)
        guide = try GuideLibrary(directory: directory, atlas: atlas)
        kinetics = try PharmacokineticsLibrary(directory: directory, atlas: atlas)
        resolver = StudyResolver(atlas: atlas, anatomy: anatomy, guide: guide, kinetics: kinetics, molecules: molecules)
        // Ordinary browsing and incoming links needn't wait for annotation indexing.
        index = Task.detached(priority: .utility) { [atlas, anatomy, guide, kinetics, molecules, research] in
            AtlasSearchIndex(atlas: atlas, anatomy: anatomy, guide: guide, kinetics: kinetics,
                             molecules: molecules, research: research)
        }
    }
}

@main
struct MechanismAtlasApp: App {
    // Every window awaits the same load. Only the catalog and the user's
    // bookshelves are shared, never a navigation path or a mutable selection.
    private let catalog = Task.detached(priority: .userInitiated) { () -> Result<(StudyLibraries, UserLibrary), Error> in
        do {
            guard let directory = Bundle.main.url(forResource: "Content", withExtension: nil) else {
                throw AtlasError("The bundled edition is missing.")
            }
            let libraries = try StudyLibraries(directory: directory)
            var namespace = "StudyLibrary"
            #if DEBUG
            if let test = ProcessInfo.processInfo.environment["ATLAS_TEST_LIBRARY"] {
                namespace = "UITests." + test
            }
            #endif
            let shelf = await UserLibrary(ids: Set(libraries.atlas.drugs.keys), namespace: namespace)
            return .success((libraries, shelf))
        } catch {
            return .failure(error)
        }
    }

    var body: some Scene {
        WindowGroup { AtlasWindow(catalog: catalog) }
        #if os(macOS)
        .defaultSize(width: 1060, height: 780)
        #endif
    }
}

/// Capture URLs even during a cold start. A new delivery of the very same
/// URL is a new request, while a SwiftUI redraw is not.
struct IncomingLink: Equatable {
    let id = UUID()
    let url: URL
}

private struct AtlasWindow: View {
    let catalog: Task<Result<(StudyLibraries, UserLibrary), Error>, Never>
    @State private var loaded: Result<(StudyLibraries, UserLibrary), Error>?
    @State private var link: IncomingLink?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            switch loaded {
            case nil:
                ProgressView("Opening the offline atlas…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .success(let edition):
                LibraryView(libraries: edition.0, link: link)
                    .environment(edition.1)
                    .onChange(of: phase) { if phase != .active { edition.1.flush() } }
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
        // Prefer an active window on multi-scene platforms. Without an
        // explicit preference, an incoming link can create another window
        // and leave the original reader sheet above the new destination.
        .handlesExternalEvents(preferring: phase == .active ? ["*"] : [], allowing: ["*"])
        .onOpenURL { link = IncomingLink(url: $0) }
        .task { loaded = await catalog.value }
    }
}
