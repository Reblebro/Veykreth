import XCTest
@testable import VeykrethCore

final class WorkshopTests: XCTestCase {
    func testDriveConsumesEnergyAndAdvances() throws {
        let host = try Workshop()
        XCTAssertTrue(try host.drive())
        XCTAssertEqual(try host.state("energy").value, 90)
        XCTAssertEqual(try host.state("distance").value, 20)
    }
    func testFrozenEnergyRemainsWhileDriving() throws {
        let host = try Workshop()
        try host.freeze("energy", enabled: true)
        XCTAssertTrue(try host.drive())
        XCTAssertEqual(try host.state("energy").value, 100)
        XCTAssertEqual(try host.state("distance").value, 20)
        try host.undo()
        XCTAssertTrue(try host.drive())
        XCTAssertEqual(try host.state("energy").value, 90)
    }
    func testDepletionRechargeAndBounds() throws {
        let host = try Workshop()
        try host.edit("energy", to: 0)
        XCTAssertFalse(try host.drive())
        XCTAssertThrowsError(try host.edit("speed", to: 201))
        XCTAssertTrue(try host.recharge())
        try host.edit("distance", to: 999_999)
        XCTAssertTrue(try host.drive())
        XCTAssertEqual(try host.state("distance").value, 1_000_000)
    }
    func testFreezeDistanceAndRecharge() throws {
        let host = try Workshop()
        try host.edit("energy", to: 50)
        try host.freeze("energy", enabled: true)
        XCTAssertFalse(try host.recharge())
        try host.freeze("distance", enabled: true)
        XCTAssertTrue(try host.drive())
        XCTAssertEqual(try host.state("distance").value, 0)
        XCTAssertEqual(try host.state("energy").value, 50)
    }
}
