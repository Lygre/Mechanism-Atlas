import AtlasCore
import SwiftUI

@main
struct MechanismAtlasApp: App {
    private let catalog: Result<Atlas, Error> = Result {
        guard let directory = Bundle.main.url(forResource: "Content", withExtension: nil) else {
            throw AtlasError("The bundled edition is missing.")
        }
        return try Atlas.load(directory: directory)
    }

    var body: some Scene {
        WindowGroup {
            switch catalog {
            case .success(let atlas): LibraryView(atlas: atlas)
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
