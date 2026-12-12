import Foundation
import XCTest
@testable import AtlasCore

final class UserLibraryTests: XCTestCase {
    private let ids = Set((0...25).map(String.init) + ["albuterol", "caffeine"])

    @MainActor
    func testWindowsShareFavoritesButKeepTheirOwnStudyAndHistoryIsBounded() throws {
        let name = "AtlasTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let shared = UserLibrary(ids: ids, defaults: defaults)
        var first = StudySnapshot(drugID: "albuterol", topic: .pathway)
        first.guideTarget = "28"
        first.guideRow = 3564
        shared.record(first)
        var second = try XCTUnwrap(shared.recents.first)
        second.topic = .anatomy
        shared.record(second)
        shared.toggleFavorite("albuterol")
        shared.toggleFavorite("salbutamol") // Only canonical IDs can be stored.
        XCTAssertEqual(shared.favorites, ["albuterol"])
        XCTAssertEqual(first.topic, .pathway)
        XCTAssertEqual(shared.recents, [second])
        for id in 0...25 { shared.record(StudySnapshot(drugID: String(id))) }
        shared.record(StudySnapshot(drugID: "10", topic: .evidence))
        XCTAssertEqual(shared.recents.count, 20)
        XCTAssertEqual(shared.recents.first?.drugID, "10")
        XCTAssertEqual(shared.recents.last?.drugID, "6")
        XCTAssertEqual(Set(shared.recents.map(\.drugID)).count, 20)
        shared.removeRecent("10")
        let reopened = UserLibrary(ids: ids, defaults: defaults)
        XCTAssertEqual(reopened.recents.count, 19)
        XCTAssertEqual(reopened.recents.first?.drugID, "25")
        reopened.clearHistory()
        XCTAssertEqual(reopened.favorites, ["albuterol"])
        reopened.record(second)
        reopened.toggleFavorite("albuterol")
        XCTAssertEqual(reopened.recents, [second])
        XCTAssertTrue(UserLibrary(ids: ids, defaults: defaults).favorites.isEmpty)
    }

    @MainActor
    func testMigrationAndPerRecordRecoveryAfterCorruptionOrEditionChange() throws {
        let name = "AtlasTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let old = StudySnapshot(drugID: "caffeine", topic: .kinetics)
        let encoder = JSONEncoder()
        let data = try encoder.encode(old)
        let missing = try encoder.encode(StudySnapshot(drugID: "removed"))
        defaults.set([Data([1]), data, missing, "malformed", data] as [Any], forKey: "StudyLibrary.recents")
        defaults.set(try encoder.encode(["removed", "albuterol"]), forKey: "StudyLibrary.favorites")
        let shelf = UserLibrary(ids: ids, defaults: defaults)
        XCTAssertEqual(shelf.favorites, ["albuterol"])
        XCTAssertEqual(shelf.recents, [old])
        var current = old
        current.molecule.camera.rotate(dx: 0.4, dy: 0.15)
        shelf.record(current)
        shelf.flush()
        defaults.set(Data([9]), forKey: "StudyLibrary.favorites")
        let restored = UserLibrary(ids: ids, defaults: defaults)
        XCTAssertEqual(restored.recents, [current])
        XCTAssertTrue(restored.favorites.isEmpty)
        restored.toggleFavorite("albuterol")
        defaults.set("bad", forKey: "StudyLibrary.recents")
        let recovered = UserLibrary(ids: ids, defaults: defaults)
        XCTAssertTrue(recovered.recents.isEmpty)
        XCTAssertEqual(recovered.favorites, ["albuterol"])
    }
}
