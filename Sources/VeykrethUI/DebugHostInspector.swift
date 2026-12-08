#if DEBUG && canImport(SwiftUI)
import SwiftUI
import VeykrethCore

@MainActor
private final class InspectorViewModel: ObservableObject {
    private let session: DebugInspectorSession
    @Published private(set) var snapshot: DebugInspectorSnapshot
    @Published var input = ""
    @Published private(set) var message = ""
    @Published private(set) var liveError = false

    init(host: DebugHost) {
        let session = DebugInspectorSession(host: host)
        self.session = session
        snapshot = session.snapshot
        refresh()
    }

    func refresh() {
        do {
            let wasEmpty = snapshot.current == nil
            let next = try session.refresh()
            if snapshot != next { snapshot = next }
            if wasEmpty, let field = next.current { input = String(field.reading.value) }
            if liveError { liveError = false; message = "" }
        } catch {
            liveError = true
            message = "The game did not return a valid reading."
        }
    }

    func select(_ id: String) { accept("", { try session.select(id) }) }
    func reload() { accept("Loaded the live value.", { try session.reloadValue() }) }
    func apply() { accept("Applied to the game.", { try session.apply(input) }) }
    func undo() { accept("Last inspector edit undone.", { try session.undo() }) }

    private func accept(_ label: String, _ action: () throws -> DebugInspectorSnapshot) {
        do {
            snapshot = try action()
            input = snapshot.current.map { String($0.reading.value) } ?? ""
            message = label
            liveError = false
        } catch {
            snapshot = session.snapshot
            if error as? DebugInspectorError == .invalidInteger {
                message = "Enter a whole number."
            } else if let hostError = error as? DebugHostError {
                switch hostError {
                case .staleRevision:
                    message = "The game changed this value. Reload it before editing."
                case .outOfRange:
                    message = "That number is outside the game’s allowed range."
                case .noUndo:
                    message = "There is no inspector edit to undo for this field."
                case .hostRejected:
                    message = "The game rejected that change. No retry was attempted."
                case .invalidHostReading, .invalidHostReceipt:
                    message = "The game returned an inconsistent result. Check the live value before retrying."
                default:
                    message = "This value cannot be edited right now."
                }
            } else {
                message = "The inspector could not apply that action."
            }
        }
    }
}

/// A live editor embedded by the current game's own development build.
/// It cannot discover, attach to, or write state in any other application.
@MainActor
public struct DebugHostInspector: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model: InspectorViewModel
    @FocusState private var typingValue: Bool

    public init(host: DebugHost) {
        _model = StateObject(wrappedValue: InspectorViewModel(host: host))
    }

    private func submit() {
        if !model.snapshot.isStale && !model.liveError { model.apply() }
        typingValue = false
    }

    public var body: some View {
        Form {
            Section("Game values") {
                if model.snapshot.ids.isEmpty {
                    Text("This game has not exposed any debug values.")
                } else {
                    Picker("Value", selection: Binding(
                        get: { model.snapshot.current?.id ?? "" },
                        set: { model.select($0) }
                    )) {
                        if model.snapshot.current == nil {
                            Text("Choose a value").tag("")
                        }
                        ForEach(model.snapshot.ids, id: \.self) { id in
                            Text(id).tag(id)
                        }
                    }
                    .accessibilityIdentifier("veykreth-inspector.field")
                }
            }
            if let field = model.snapshot.current {
                Section("Live value") {
                    HStack {
                        Text("Current")
                        Spacer()
                        Text(String(field.reading.value))
                            .monospacedDigit()
                            .accessibilityIdentifier("veykreth-inspector.live")
                    }
                    if field.canEdit {
                        Text("Allowed: \(field.range.lowerBound) through \(field.range.upperBound)")
                            .font(.footnote)
                        if model.snapshot.isStale {
                            Text("Changed in the game while you were editing. Reload before applying.")
                                .foregroundColor(.orange)
                                .accessibilityIdentifier("veykreth-inspector.stale")
                        }
                        TextField("New whole number", text: $model.input)
                            .accessibilityIdentifier("veykreth-inspector.input")
                            .focused($typingValue)
                            .submitLabel(.done)
                            .onSubmit { submit() }
                        Button("Apply") { submit() }
                            .disabled(model.snapshot.isStale || model.liveError)
                        Button("Reload live value") { model.reload() }
                        Button("Undo my last edit") { model.undo() }
                            .disabled(model.snapshot.isStale || model.liveError)
                    } else {
                        Text("Read only").foregroundColor(.secondary)
                    }
                }
            }
            if !model.message.isEmpty {
                Section("Inspector status") {
                    Text(model.message).accessibilityIdentifier("veykreth-inspector.status")
                }
            }
        }
        .navigationTitle("Veykreth Inspector")
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                model.refresh()
                do { try await Task.sleep(nanoseconds: 500_000_000) }
                catch { return }
            }
        }
    }
}
#endif
