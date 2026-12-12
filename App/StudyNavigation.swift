import AtlasCore
import SwiftUI

enum LibraryRoute: Hashable {
    case systems, targets, search, recent, favorites
    case drugs(collection: String? = nil, origin: StudyLocation = .drug)
    case matches(AtlasSearchHit)
    case study(StudySnapshot)
}

/// A resolver can read one structure from disk. Finish that check before
/// changing the path, dismissing a sheet, or allowing the inspector to record.
@MainActor @Observable
final class StudyNavigation {
    let resolver: StudyResolver
    var path = [LibraryRoute]()
    var stackID = UUID()
    var showingEdition = false
    var failure: String?
    private var pending: Task<Void, Never>?

    init(resolver: StudyResolver) {
        self.resolver = resolver
    }

    func open(_ destination: StudyDestination) {
        resolve { try $0.resolve(destination) }
    }

    func receive(_ link: IncomingLink) {
        resolve(replacing: true) { try $0.resolve(link.url) }
    }

    func resume(_ study: StudySnapshot) {
        resolve { resolver in
            guard let restored = resolver.restore(study) else {
                throw AtlasError("This study is no longer available in the current edition.")
            }
            return restored
        }
    }

    func reset() {
        pending?.cancel()
        failure = nil
        showingEdition = false
        path = []
        stackID = UUID()
    }

    private func resolve(replacing: Bool = false, _ load: @escaping (StudyResolver) throws -> StudySnapshot) {
        pending?.cancel()
        pending = Task { [weak self, resolver] in
            let result = await Task.detached(priority: .userInitiated) { Result { try load(resolver) } }.value
            guard let self, !Task.isCancelled else { return }
            switch result {
            case .success(let study):
                self.failure = nil
                if replacing {
                    // Replace the owning stack, including any presented reader.
                    // Repeating a URL must also discard the old inspector's @State.
                    self.showingEdition = false
                    self.stackID = UUID()
                    self.path = [.study(study)]
                } else {
                    self.path.append(.study(study))
                }
            case .failure(let error):
                self.failure = error.localizedDescription
            }
        }
    }
}

extension View {
    func studyActions(_ study: StudySnapshot) -> some View {
        toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                FavoriteButton(drugID: study.drugID)
                StudyLinkButton(study: study)
            }
        }
    }

    func linkAlerts() -> some View {
        safeAreaInset(edge: .top) { LinkFailure() }
    }
}

/// Also displayed inside modal sheets, so a stale link never forces the
/// student to dismiss the current page just to learn why it didn't open.
private struct LinkFailure: View {
    @Environment(StudyNavigation.self) private var navigation

    var body: some View {
        if let message = navigation.failure {
            VStack(alignment: .leading, spacing: 8) {
                Label("Study unavailable", systemImage: "exclamationmark.triangle").font(.headline)
                Text(message).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Go to Library") { navigation.reset() }
                    Button("Dismiss") { navigation.failure = nil }.accessibilityIdentifier("dismiss-link-error")
                }.buttonStyle(.bordered)
            }
            .padding().frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial)
        }
    }
}

struct FavoriteButton: View {
    let drugID: String
    var name: String? = nil
    @Environment(UserLibrary.self) private var library

    var body: some View {
        let saved = library.favorites.contains(drugID)
        let title = name.map { saved ? "Remove \($0) from Favorites" : "Add \($0) to Favorites" }
            ?? (saved ? "Remove from Favorites" : "Add to Favorites")
        Button { library.toggleFavorite(drugID) } label: {
            Label(title, systemImage: saved ? "star.fill" : "star").labelStyle(.iconOnly)
                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.borderless).help(title)
            .accessibilityIdentifier("favorite-" + drugID)
            .accessibilityValue(saved ? "Saved" : "Unsaved")
    }
}

struct StudyLinkButton: View {
    let study: StudySnapshot
    @Environment(StudyNavigation.self) private var navigation
    @State private var copied = false

    var body: some View {
        if let url = navigation.resolver.url(for: study) {
            Menu {
                Button {
                    #if os(macOS)
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(url.absoluteString, forType: .string)
                    #else
                    UIPasteboard.general.string = url.absoluteString
                    #endif
                    copied = true
                } label: {
                    Label("Copy Study Link", systemImage: "link")
                }.accessibilityIdentifier("copy-study-link")
                ShareLink(item: url, message: Text("Open this study with Mechanism Atlas installed.")) {
                    Label("Share Study Link", systemImage: "square.and.arrow.up")
                }
                Text("Recipients need Mechanism Atlas installed.")
            } label: {
                Label(copied ? "Link copied" : "Share study", systemImage: copied ? "checkmark" : "square.and.arrow.up")
            }
            .accessibilityIdentifier("study-link")
            .task(id: copied) {
                if copied {
                    try? await Task.sleep(for: .seconds(2))
                    copied = false
                }
            }
        }
    }
}
