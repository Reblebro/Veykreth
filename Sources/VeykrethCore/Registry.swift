public enum RegistryError: Error, Equatable {
    case invalidID, duplicateID, unknownID, outOfRange, noUndo, staleUndo
}

public struct ValueState: Equatable {
    public let value: Int64
    public let range: ClosedRange<Int64>
    public let frozen: Bool
}

public struct AuditEvent: Equatable {
    public let id: String
    public let action: String
    public let before: ValueState
    public let after: ValueState
}

/// Host-owned, explicitly registered values. Use on one serialized executor.
/// No process discovery, arbitrary memory access, network access or persistence.
public final class Registry {
    private var values: [String: ValueState] = [:]
    private var history: [AuditEvent] = []
    public private(set) var audit: [AuditEvent] = []

    public init() {}
    public var ids: [String] { values.keys.sorted() }

    public func register(_ id: String, value: Int64, range: ClosedRange<Int64>) throws {
        guard !id.isEmpty else { throw RegistryError.invalidID }
        guard values[id] == nil else { throw RegistryError.duplicateID }
        guard range.contains(value) else { throw RegistryError.outOfRange }
        values[id] = ValueState(value: value, range: range, frozen: false)
    }

    public func state(_ id: String) throws -> ValueState {
        guard let state = values[id] else { throw RegistryError.unknownID }
        return state
    }

    private func change(_ id: String, _ before: ValueState, _ after: ValueState,
                        action: String, undoable: Bool) {
        guard before != after else { return }
        values[id] = after
        let event = AuditEvent(id: id, action: action, before: before, after: after)
        audit.append(event)
        if audit.count > 128 { audit.removeFirst() }
        if undoable {
            history.append(event)
            if history.count > 32 { history.removeFirst() }
        }
    }

    public func edit(_ id: String, to value: Int64) throws {
        let old = try state(id)
        guard old.range.contains(value) else { throw RegistryError.outOfRange }
        change(id, old, ValueState(value: value, range: old.range, frozen: old.frozen),
               action: "edit", undoable: true)
    }

    public func freeze(_ id: String, enabled: Bool) throws {
        let old = try state(id)
        change(id, old, ValueState(value: old.value, range: old.range, frozen: enabled),
               action: enabled ? "freeze" : "unfreeze", undoable: true)
    }

    /// Returns false if the host write is blocked by a freeze.
    @discardableResult
    public func hostWrite(_ id: String, value: Int64) throws -> Bool {
        let old = try state(id)
        guard old.range.contains(value) else { throw RegistryError.outOfRange }
        guard !old.frozen else { return false }
        change(id, old, ValueState(value: value, range: old.range, frozen: false),
               action: "hostWrite", undoable: false)
        return true
    }

    public func undo() throws {
        guard let last = history.last else { throw RegistryError.noUndo }
        guard try state(last.id) == last.after else { throw RegistryError.staleUndo }
        history.removeLast()
        change(last.id, last.after, last.before, action: "undo", undoable: false)
    }
}
