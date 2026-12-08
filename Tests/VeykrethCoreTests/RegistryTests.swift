import XCTest
@testable import VeykrethCore

final class RegistryTests: XCTestCase {
    func makeRegistry() throws -> Registry {
        let r = Registry()
        try r.register("demo.energy", value: 100, range: 0...1000)
        return r
    }

    func testRegisterAndEdit() throws {
        let r = try makeRegistry()
        XCTAssertEqual(r.ids, ["demo.energy"])
        try r.edit("demo.energy", to: 500)
        XCTAssertEqual(try r.state("demo.energy").value, 500)
    }

    func testRejectInvalidValues() throws {
        let r = try makeRegistry()
        XCTAssertThrowsError(try r.edit("demo.energy", to: 1001))
        XCTAssertThrowsError(try r.hostWrite("demo.energy", value: -1))
        XCTAssertEqual(try r.state("demo.energy").value, 100)
    }

    func testRejectUnknownAndDuplicateIDs() throws {
        let r = try makeRegistry()
        XCTAssertThrowsError(try r.edit("unknown", to: 5))
        XCTAssertThrowsError(try r.register("demo.energy", value: 1, range: 0...2))
        XCTAssertThrowsError(try r.register("", value: 1, range: 0...2))
    }

    func testFreezeAndUnfreeze() throws {
        let r = try makeRegistry()
        try r.freeze("demo.energy", enabled: true)
        XCTAssertFalse(try r.hostWrite("demo.energy", value: 50))
        XCTAssertEqual(try r.state("demo.energy").value, 100)
        try r.freeze("demo.energy", enabled: false)
        XCTAssertTrue(try r.hostWrite("demo.energy", value: 50))
        XCTAssertEqual(try r.state("demo.energy").value, 50)
    }

    func testUndo() throws {
        let r = try makeRegistry()
        try r.edit("demo.energy", to: 500)
        try r.freeze("demo.energy", enabled: true)
        try r.undo()
        XCTAssertFalse(try r.state("demo.energy").frozen)
        try r.undo()
        XCTAssertEqual(try r.state("demo.energy").value, 100)
        XCTAssertThrowsError(try r.undo())
    }

    func testStaleUndo() throws {
        let r = try makeRegistry()
        try r.edit("demo.energy", to: 500)
        try r.hostWrite("demo.energy", value: 400)
        XCTAssertThrowsError(try r.undo()) { error in
            XCTAssertEqual(error as? RegistryError, .staleUndo)
        }
        XCTAssertEqual(try r.state("demo.energy").value, 400)
    }

    func testAuditBoundAndNoOp() throws {
        let r = try makeRegistry()
        try r.edit("demo.energy", to: 100)
        XCTAssertTrue(r.audit.isEmpty)
        for i in 0..<150 { try r.hostWrite("demo.energy", value: Int64(i)) }
        XCTAssertEqual(r.audit.count, 128)
    }

    func testInt64Boundary() throws {
        let r = Registry()
        try r.register("demo.limit", value: 0, range: 0...Int64.max)
        try r.edit("demo.limit", to: Int64.max)
        XCTAssertEqual(try r.state("demo.limit").value, Int64.max)
    }
}
