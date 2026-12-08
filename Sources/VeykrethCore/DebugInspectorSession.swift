#if DEBUG
import Foundation

public enum DebugInspectorError: Error, Equatable, Sendable {
    case noSelection, invalidInteger
}

public struct DebugInspectorSnapshot: Equatable, Sendable {
    public let ids: [String]
    public let current: DebugField?
    /// The selected field at the moment editing began. Polling never advances it.
    public let baseline: DebugField?

    public var isStale: Bool {
        guard let current, let baseline else { return false }
        return current.reading != baseline.reading
    }
}

/// Keeps the value being edited separate from the continuously updated display.
/// All I/O goes through the current application's explicitly registered host.
@MainActor
public final class DebugInspectorSession {
    private let host: DebugHost
    public private(set) var snapshot: DebugInspectorSnapshot

    public init(host: DebugHost) {
        self.host = host
        snapshot = DebugInspectorSnapshot(ids: host.ids, current: nil, baseline: nil)
    }

    @discardableResult
    public func select(_ id: String) throws -> DebugInspectorSnapshot {
        let current = try host.field(id)
        snapshot = DebugInspectorSnapshot(ids: host.ids, current: current, baseline: current)
        return snapshot
    }

    @discardableResult
    public func refresh() throws -> DebugInspectorSnapshot {
        let ids = host.ids
        if let id = snapshot.current?.id {
            snapshot = DebugInspectorSnapshot(ids: ids, current: try host.field(id), baseline: snapshot.baseline)
        } else if let first = ids.first {
            return try select(first)
        } else {
            snapshot = DebugInspectorSnapshot(ids: ids, current: nil, baseline: nil)
        }
        return snapshot
    }

    @discardableResult
    public func reloadValue() throws -> DebugInspectorSnapshot {
        guard let id = snapshot.current?.id else { return try refresh() }
        return try select(id)
    }

    @discardableResult
    public func apply(_ input: String) throws -> DebugInspectorSnapshot {
        let valueText = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int64(valueText) else { throw DebugInspectorError.invalidInteger }
        let baseline = try freshEditableBaseline()
        let result = try host.edit(baseline.id, to: value, expecting: baseline.reading.revision)
        return stayOn(baseline, with: result)
    }

    @discardableResult
    public func undo() throws -> DebugInspectorSnapshot {
        let baseline = try freshEditableBaseline()
        let result = try host.undo(baseline.id)
        return stayOn(baseline, with: result)
    }

    private func freshEditableBaseline() throws -> DebugField {
        try refresh()
        guard let base = snapshot.baseline, let current = snapshot.current else {
            throw DebugInspectorError.noSelection
        }
        guard current.canEdit else { throw DebugHostError.readOnly }
        guard base.reading.revision == current.reading.revision else {
            throw DebugHostError.staleRevision(expected: base.reading.revision, actual: current.reading.revision)
        }
        guard base.reading.value == current.reading.value else {
            throw DebugHostError.invalidHostReading
        }
        return base
    }

    private func stayOn(_ original: DebugField, with reading: DebugReading) -> DebugInspectorSnapshot {
        let updated = DebugField(id: original.id, range: original.range, canEdit: original.canEdit, reading: reading)
        snapshot = DebugInspectorSnapshot(ids: host.ids, current: updated, baseline: updated)
        return snapshot
    }
}
#endif
