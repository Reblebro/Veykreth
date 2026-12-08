/// A fictional vehicle test bench owned by the demo, not connected to any other app.
/// All operations must run on the same serialized executor.
public final class Workshop {
    private let registry = Registry()
    public init() throws {
        try registry.register("energy", value: 100, range: 0...100)
        try registry.register("speed", value: 20, range: 0...200)
        try registry.register("distance", value: 0, range: 0...1_000_000)
    }
    public var ids: [String] { registry.ids }
    public var audit: [AuditEvent] { registry.audit }
    public func state(_ id: String) throws -> ValueState { try registry.state(id) }
    public func edit(_ id: String, to value: Int64) throws { try registry.edit(id, to: value) }
    public func freeze(_ id: String, enabled: Bool) throws { try registry.freeze(id, enabled: enabled) }
    public func undo() throws { try registry.undo() }

    @discardableResult public func drive() throws -> Bool {
        let energy = try state("energy").value
        guard energy >= 10 else { return false }
        let speed = try state("speed").value
        let distance = try state("distance").value
        try registry.hostWrite("energy", value: energy - 10)
        try registry.hostWrite("distance", value: min(1_000_000, distance + speed))
        return true
    }
    @discardableResult public func recharge() throws -> Bool {
        try registry.hostWrite("energy", value: 100)
    }
}
