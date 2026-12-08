#if canImport(SwiftUI)
import SwiftUI
import Foundation
import VeykrethCore

@MainActor
final class WorkshopModel: ObservableObject {
    // The demo registers three constant, valid identifiers and ranges.
    private let host = try! Workshop()
    @Published private(set) var values: [String: ValueState] = [:]
    @Published private(set) var audit: [AuditEvent] = []
    @Published private(set) var message = "Ready"
    init() { refresh() }
    private func refresh() {
        values = Dictionary(uniqueKeysWithValues: host.ids.compactMap { id in
            (try? host.state(id)).map { (id, $0) }
        })
        audit = host.audit
    }
    private func perform(_ action: () throws -> String) {
        do { message = try action() } catch { message = "Rejected: \(error)" }
        refresh()
    }
    func edit(_ id: String, text: String) {
        perform {
            guard let number = Int64(text.trimmingCharacters(in: .whitespacesAndNewlines)) else {
                return "Enter a whole number within the displayed range."
            }
            try host.edit(id, to: number)
            return "Updated \(id)"
        }
    }
    func toggleFreeze(_ id: String) {
        perform {
            let enabled = !(try host.state(id).frozen)
            try host.freeze(id, enabled: enabled)
            return enabled ? "Frozen: \(id)" : "Unfrozen: \(id)"
        }
    }
    func drive() { perform { try host.drive() ? "Drive complete" : "Recharge required" } }
    func recharge() { perform { try host.recharge() ? "Recharged" : "Energy is frozen" } }
    func undo() { perform { try host.undo(); return "Last operator change undone" } }
}

/// Native panel for the Veykreth-owned demonstration only.
@MainActor
public struct WorkshopView: View {
    @StateObject private var model = WorkshopModel()
    @State private var selection = "energy"
    @State private var input = ""
    @FocusState private var editingValue: Bool
    private func applyEdit() {
        model.edit(selection, text: input)
        editingValue = false
    }
    public init() {}
    public var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("OMNIVARETH / LAB").font(.caption).foregroundColor(.secondary)
                    Text("Vehicle test bench").font(.title.bold())
                    Text("Live state in our own simulation. No external app connection.").font(.footnote)
                    ForEach(model.values.keys.sorted(), id: \.self) { id in
                        if let value = model.values[id] {
                            HStack {
                                Text(id.capitalized)
                                Spacer()
                                Text(String(value.value)).monospacedDigit()
                                    .accessibilityIdentifier("workbench.value.\(id)")
                                if value.frozen { Image(systemName: "lock.fill") }
                            }
                        }
                    }
                    HStack {
                        Button("Drive") { model.drive() }.buttonStyle(.borderedProminent)
                        Button("Recharge") { model.recharge() }.buttonStyle(.bordered)
                    }
                    Divider()
                    Text("Runtime inspector").font(.headline)
                    Picker("Value", selection: $selection) {
                        ForEach(model.values.keys.sorted(), id: \.self) { Text($0).tag($0) }
                    }.pickerStyle(.segmented)
                    if let value = model.values[selection] {
                        Text("Allowed: \(value.range.lowerBound)...\(value.range.upperBound)").font(.caption)
                        TextField("New integer", text: $input)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("workbench.newValue")
                            .focused($editingValue)
                            .submitLabel(.done)
                            .onSubmit { applyEdit() }
                        HStack {
                            Button("Apply") { applyEdit() }.buttonStyle(.borderedProminent)
                            Button(value.frozen ? "Unfreeze" : "Freeze") { model.toggleFreeze(selection) }.buttonStyle(.bordered)
                            Button("Undo") { model.undo() }.buttonStyle(.bordered)
                        }
                    }
                    Text(model.message).font(.footnote).accessibilityLabel("Status: \(model.message)")
                    Divider()
                    Text("Recent changes").font(.headline)
                    ForEach(Array(model.audit.suffix(8).reversed().enumerated()), id: \.offset) { item in
                        let event = item.element
                        Text("\(event.id): \(event.action) | \(event.before.value) → \(event.after.value)")
                            .font(.caption).monospacedDigit()
                    }
                }.padding()
            }.navigationTitle("Veykreth")
        }
    }
}
#endif
