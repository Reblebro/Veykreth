import XCTest
@testable import VeykrethCore

final class RecoveryTests: XCTestCase {
    func testHostRoundTripInvalidatesOldEdit() throws {
        let r = Registry()
        try r.register("energy", value: 100, range: 0...1000)
        try r.edit("energy", to: 500)
        try r.hostWrite("energy", value: 400)
        try r.hostWrite("energy", value: 500)
        XCTAssertThrowsError(try r.undo()) { XCTAssertEqual($0 as? RegistryError, .staleUndo) }
        XCTAssertEqual(try r.state("energy").value, 500)
    }

    func testUndoUnfreezePreservesHostProgress() throws {
        let r = Registry()
        try r.register("energy", value: 100, range: 0...1000)
        try r.freeze("energy", enabled: true)
        try r.freeze("energy", enabled: false)
        try r.hostWrite("energy", value: 80)
        try r.undo()
        XCTAssertEqual(try r.state("energy").value, 80)
        XCTAssertTrue(try r.state("energy").frozen)
    }

    func testStaleUndoDoesNotBlockOtherFields() throws {
        let r = Registry()
        try r.register("speed", value: 20, range: 0...200)
        try r.register("energy", value: 100, range: 0...1000)
        try r.edit("speed", to: 40)
        try r.edit("energy", to: 50)
        try r.hostWrite("energy", value: 30)
        XCTAssertThrowsError(try r.undo()) { XCTAssertEqual($0 as? RegistryError, .staleUndo) }
        try r.undo()
        XCTAssertEqual(try r.state("speed").value, 20)
        XCTAssertEqual(try r.state("energy").value, 30)
    }

    func testNoOpHostWriteDoesNotInvalidateEdit() throws {
        let r = Registry()
        try r.register("energy", value: 100, range: 0...1000)
        try r.edit("energy", to: 80)
        try r.hostWrite("energy", value: 80)
        try r.undo()
        XCTAssertEqual(try r.state("energy").value, 100)
    }
}
