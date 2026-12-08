#if DEBUG
import XCTest
@testable import VeykrethCore

final class DebugHostTests: XCTestCase {
    @MainActor
    private final class Wallet {
        var coins: Int64 = 20
        var revision: UInt64 = 0
        var mileage: Int64 = 100
        var reject = false

        func read() -> DebugReading { DebugReading(value: coins, revision: revision) }
        func set(_ expected: UInt64, _ value: Int64) -> Bool {
            guard !reject, expected == revision else { return false }
            coins = value
            revision += 1
            return true
        }
        func gameChange(to value: Int64) {
            coins = value
            revision += 1
        }
    }

    func testEditingChangesTheGameOwnedWalletAndUndoOnlyTouchesCoins() async throws {
        try await MainActor.run {
            let wallet = Wallet(), host = DebugHost()
            try host.register("coins", range: 0...1000, read: wallet.read, write: wallet.set)
            let before = try host.field("coins").reading
            XCTAssertEqual(try host.edit("coins", to: 75, expecting: before.revision).value, 75)
            XCTAssertEqual(wallet.coins, 75)
            wallet.mileage = 500
            XCTAssertEqual(try host.undo("coins").value, 20)
            XCTAssertEqual(wallet.coins, 20)
            XCTAssertEqual(wallet.mileage, 500)
            XCTAssertEqual(host.audit.map(\.kind), [.edit, .undo])
            XCTAssertThrowsError(try host.undo("coins")) {
                XCTAssertEqual($0 as? DebugHostError, .noUndo)
            }
        }
    }

    func testExplicitReadOnlyFieldUnknownFieldAndBounds() async throws {
        try await MainActor.run {
            let wallet = Wallet(), host = DebugHost()
            try host.register("coins", range: 0...1000, read: wallet.read, write: wallet.set)
            try host.register("mileage", range: 0...1000, read: {
                DebugReading(value: wallet.mileage, revision: 0)
            })
            XCTAssertEqual(host.ids, ["coins", "mileage"])
            XCTAssertFalse(try host.field("mileage").canEdit)
            XCTAssertThrowsError(try host.edit("mileage", to: 999, expecting: 0)) {
                XCTAssertEqual($0 as? DebugHostError, .readOnly)
            }
            XCTAssertThrowsError(try host.edit("private.coins", to: 999, expecting: 0)) {
                XCTAssertEqual($0 as? DebugHostError, .unknownID)
            }
            XCTAssertThrowsError(try host.edit("coins", to: 1001, expecting: 0)) {
                XCTAssertEqual($0 as? DebugHostError, .outOfRange)
            }
            XCTAssertEqual(wallet.coins, 20)
            XCTAssertTrue(host.audit.isEmpty)
        }
    }

    func testStaleEditAndUndoRefuseAnInterveningGameChangeEvenAtTheSameValue() async throws {
        try await MainActor.run {
            let wallet = Wallet(), host = DebugHost()
            try host.register("coins", range: 0...1000, read: wallet.read, write: wallet.set)
            try host.edit("coins", to: 50, expecting: 0)
            wallet.gameChange(to: 10)
            wallet.gameChange(to: 50)
            XCTAssertThrowsError(try host.edit("coins", to: 99, expecting: 1)) {
                XCTAssertEqual($0 as? DebugHostError, .staleRevision(expected: 1, actual: 3))
            }
            XCTAssertThrowsError(try host.undo("coins")) {
                XCTAssertEqual($0 as? DebugHostError, .staleRevision(expected: 1, actual: 3))
            }
            XCTAssertEqual(wallet.coins, 50)
            XCTAssertEqual(host.audit.count, 1)
        }
    }

    func testGameRejectionDoesNotChangeStateOrAudit() async throws {
        try await MainActor.run {
            let wallet = Wallet(), host = DebugHost()
            try host.register("coins", range: 0...1000, read: wallet.read, write: wallet.set)
            wallet.reject = true
            XCTAssertThrowsError(try host.edit("coins", to: 500, expecting: 0)) {
                XCTAssertEqual($0 as? DebugHostError, .hostRejected)
            }
            XCTAssertEqual(wallet.read(), DebugReading(value: 20, revision: 0))
            XCTAssertTrue(host.audit.isEmpty)
        }
    }

    func testNoOpDoesNotInvokeWriterAndInvalidReceiptIsNotAudited() async throws {
        try await MainActor.run {
            let wallet = Wallet(), host = DebugHost()
            var reportBadSuccess = false
            var calls = 0
            try host.register("coins", range: 0...1000, read: wallet.read, write: { revision, value in
                calls += 1
                return reportBadSuccess ? true : wallet.set(revision, value)
            })
            XCTAssertEqual(try host.edit("coins", to: 20, expecting: 0).revision, 0)
            XCTAssertEqual(calls, 0)
            try host.edit("coins", to: 100, expecting: 0)
            reportBadSuccess = true
            XCTAssertThrowsError(try host.edit("coins", to: 200, expecting: 1)) {
                XCTAssertEqual($0 as? DebugHostError, .invalidHostReceipt)
            }
            XCTAssertEqual(wallet.coins, 100)
            XCTAssertEqual(host.audit.count, 1)
            XCTAssertThrowsError(try host.undo("coins")) {
                XCTAssertEqual($0 as? DebugHostError, .noUndo)
            }
        }
    }

    func testBadRegistrationIsRejectedAndAuditStaysBounded() async throws {
        try await MainActor.run {
            let wallet = Wallet(), host = DebugHost()
            XCTAssertThrowsError(try host.register("../coins", range: 0...1000, read: wallet.read)) {
                XCTAssertEqual($0 as? DebugHostError, .invalidID)
            }
            try host.register("coins", range: 0...1000, read: wallet.read, write: wallet.set)
            XCTAssertThrowsError(try host.register("coins", range: 0...1000, read: wallet.read)) {
                XCTAssertEqual($0 as? DebugHostError, .duplicateID)
            }
            for value in 21...100 {
                try host.edit("coins", to: Int64(value), expecting: wallet.revision)
            }
            XCTAssertEqual(host.audit.count, DebugHost.auditLimit)
            XCTAssertEqual(host.audit.last?.after.value, 100)
        }
    }
}
#endif
