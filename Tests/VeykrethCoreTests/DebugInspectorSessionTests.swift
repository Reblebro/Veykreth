#if DEBUG
import XCTest
@testable import VeykrethCore

final class DebugInspectorSessionTests: XCTestCase {
    @MainActor
    private final class Wallet {
        private(set) var coins: Int64 = 20
        private var revision: UInt64 = 0
        func read() -> DebugReading { DebugReading(value: coins, revision: revision) }
        func edit(_ seen: UInt64, _ newValue: Int64) -> Bool {
            guard seen == revision else { return false }
            coins = newValue
            revision += 1
            return true
        }
        func gameAward() { _ = edit(revision, coins + 5) }
    }

    @MainActor
    private func fixture() throws -> (Wallet, DebugInspectorSession) {
        let wallet = Wallet(), host = DebugHost()
        try host.register("coins", range: 0...1000, read: wallet.read, write: wallet.edit)
        return (wallet, DebugInspectorSession(host: host))
    }

    func testLiveEditAndUndoUseTheGameOwnedValue() async throws {
        try await MainActor.run {
            let (wallet, inspector) = try fixture()
            XCTAssertEqual(try inspector.refresh().current?.reading.value, 20)
            XCTAssertEqual(try inspector.apply(" 75 ").current?.reading.value, 75)
            XCTAssertEqual(wallet.coins, 75)
            XCTAssertEqual(try inspector.undo().current?.reading.value, 20)
            XCTAssertEqual(wallet.coins, 20)
        }
    }

    func testPollingShowsTheGameChangeButDoesNotAdoptItAsTheEditingBaseline() async throws {
        try await MainActor.run {
            let (wallet, inspector) = try fixture()
            try inspector.refresh()
            wallet.gameAward()
            let latest = try inspector.refresh()
            XCTAssertEqual(latest.current?.reading.value, 25)
            XCTAssertEqual(latest.baseline?.reading.value, 20)
            XCTAssertTrue(latest.isStale)
            XCTAssertThrowsError(try inspector.apply("75")) {
                XCTAssertEqual($0 as? DebugHostError, .staleRevision(expected: 0, actual: 1))
            }
            XCTAssertEqual(wallet.coins, 25)
            XCTAssertFalse(try inspector.reloadValue().isStale)
            XCTAssertEqual(try inspector.apply("75").current?.reading.value, 75)
            XCTAssertEqual(wallet.coins, 75)
        }
    }

    func testApplyRechecksImmediatelyEvenWhenNoPollHappened() async throws {
        try await MainActor.run {
            let (wallet, inspector) = try fixture()
            try inspector.refresh()
            wallet.gameAward()
            XCTAssertThrowsError(try inspector.apply("500")) {
                XCTAssertEqual($0 as? DebugHostError, .staleRevision(expected: 0, actual: 1))
            }
            XCTAssertEqual(wallet.coins, 25)
        }
    }

    func testInvalidInputReadOnlyAndEmptyHost() async throws {
        try await MainActor.run {
            let (wallet, inspector) = try fixture()
            XCTAssertThrowsError(try inspector.apply("5.5")) {
                XCTAssertEqual($0 as? DebugInspectorError, .invalidInteger)
            }
            XCTAssertThrowsError(try inspector.apply("1001")) {
                XCTAssertEqual($0 as? DebugHostError, .outOfRange)
            }
            XCTAssertEqual(wallet.coins, 20)

            let host = DebugHost(), empty = DebugInspectorSession(host: host)
            XCTAssertNil(try empty.refresh().current)
            XCTAssertThrowsError(try empty.apply("10")) {
                XCTAssertEqual($0 as? DebugInspectorError, .noSelection)
            }
            try host.register("coins", range: 0...1000, read: wallet.read)
            XCTAssertEqual(try empty.refresh().current?.canEdit, false)
            XCTAssertThrowsError(try empty.apply("10")) {
                XCTAssertEqual($0 as? DebugHostError, .readOnly)
            }
            XCTAssertEqual(wallet.coins, 20)
        }
    }
}
#endif
