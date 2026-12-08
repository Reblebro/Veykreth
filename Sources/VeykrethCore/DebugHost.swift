#if DEBUG
/// A snapshot of one value deliberately exposed by a host game's debug build.
public struct DebugReading: Equatable, Sendable {
    public let value: Int64
    public let revision: UInt64

    public init(value: Int64, revision: UInt64) {
        self.value = value
        self.revision = revision
    }
}

public struct DebugField: Equatable, Sendable {
    public let id: String
    public let range: ClosedRange<Int64>
    public let canEdit: Bool
    public let reading: DebugReading
}

public struct DebugEdit: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case edit, undo }
    public let id: String
    public let kind: Kind
    public let before: DebugReading
    public let after: DebugReading
}

public enum DebugHostError: Error, Equatable, Sendable {
    case invalidID, duplicateID, unknownID, readOnly, outOfRange
    case hostRejected, invalidHostReading, invalidHostReceipt, noUndo
    case staleRevision(expected: UInt64, actual: UInt64)
    case busy
}

/// In-process inspector bindings for an explicitly participating game.
/// Available only in debug builds. No process enumeration, injection, IPC,
/// filesystem access or address-based memory operations.
@MainActor
public final class DebugHost {
    public typealias Reader = @MainActor () -> DebugReading
    /// Atomically compare the host revision and write the new value. Return
    /// false without changing state when the revision or game rules reject it.
    public typealias Writer = @MainActor (_ expectedRevision: UInt64, _ value: Int64) -> Bool

    private struct Binding {
        let range: ClosedRange<Int64>
        let read: Reader
        let write: Writer?
    }

    private var bindings: [String: Binding] = [:]
    private var lastEdit: [String: DebugEdit] = [:]
    private var mutationInProgress = false
    public private(set) var audit: [DebugEdit] = []
    public static let auditLimit = 64
    public init() {}
    public var ids: [String] { bindings.keys.sorted() }

    public func register(
        _ id: String, range: ClosedRange<Int64>, read: @escaping Reader, write: Writer? = nil
    ) throws {
        guard !mutationInProgress else { throw DebugHostError.busy }
        mutationInProgress = true
        defer { mutationInProgress = false }
        guard (1...64).contains(id.utf8.count), id.utf8.allSatisfy(Self.validIdentifierByte)
        else { throw DebugHostError.invalidID }
        guard bindings[id] == nil else { throw DebugHostError.duplicateID }
        guard range.contains(read().value) else { throw DebugHostError.invalidHostReading }
        bindings[id] = Binding(range: range, read: read, write: write)
    }

    public func field(_ id: String) throws -> DebugField {
        let binding = try binding(for: id)
        let reading = try checkedReading(of: binding)
        return DebugField(id: id, range: binding.range, canEdit: binding.write != nil, reading: reading)
    }

    @discardableResult
    public func edit(_ id: String, to value: Int64, expecting revision: UInt64) throws -> DebugReading {
        guard !mutationInProgress else { throw DebugHostError.busy }
        mutationInProgress = true
        defer { mutationInProgress = false }
        let binding = try binding(for: id)
        guard let write = binding.write else { throw DebugHostError.readOnly }
        guard binding.range.contains(value) else { throw DebugHostError.outOfRange }
        let before = try checkedReading(of: binding)
        try require(revision, equals: before.revision)
        if value == before.value { return before }
        let after = try commit(value, at: before, binding: binding, write: write, id: id)
        let event = DebugEdit(id: id, kind: .edit, before: before, after: after)
        lastEdit[id] = event
        append(event)
        return after
    }

    /// Undo one inspector edit for this field only, and only if the game has
    /// made no intervening change to this field's revision.
    @discardableResult
    public func undo(_ id: String) throws -> DebugReading {
        guard !mutationInProgress else { throw DebugHostError.busy }
        mutationInProgress = true
        defer { mutationInProgress = false }
        let binding = try binding(for: id)
        guard let write = binding.write else { throw DebugHostError.readOnly }
        guard let original = lastEdit[id] else { throw DebugHostError.noUndo }
        let before = try checkedReading(of: binding)
        try require(original.after.revision, equals: before.revision)
        guard before.value == original.after.value else { throw DebugHostError.invalidHostReading }
        let after = try commit(original.before.value, at: before, binding: binding, write: write, id: id)
        lastEdit[id] = nil
        append(DebugEdit(id: id, kind: .undo, before: before, after: after))
        return after
    }

    private func binding(for id: String) throws -> Binding {
        guard let binding = bindings[id] else { throw DebugHostError.unknownID }
        return binding
    }

    private func checkedReading(of binding: Binding) throws -> DebugReading {
        let reading = binding.read()
        guard binding.range.contains(reading.value) else { throw DebugHostError.invalidHostReading }
        return reading
    }

    private func require(_ expected: UInt64, equals actual: UInt64) throws {
        guard expected == actual else { throw DebugHostError.staleRevision(expected: expected, actual: actual) }
    }

    private func commit(_ value: Int64, at before: DebugReading, binding: Binding,
                        write: Writer, id: String) throws -> DebugReading {
        guard before.revision < UInt64.max, write(before.revision, value) else {
            throw DebugHostError.hostRejected
        }
        let after = binding.read()
        guard after.value == value, after.revision > before.revision else {
            // A broken host contract may already have changed game state. Do
            // not manufacture an audit receipt or reuse a potentially stale undo.
            lastEdit[id] = nil
            throw DebugHostError.invalidHostReceipt
        }
        return after
    }

    private func append(_ event: DebugEdit) {
        audit.append(event)
        if audit.count > Self.auditLimit { audit.removeFirst() }
    }

    private static func validIdentifierByte(_ b: UInt8) -> Bool {
        (65...90).contains(b) || (97...122).contains(b) || (48...57).contains(b)
            || b == 45 || b == 46 || b == 95
    }
}
#endif
