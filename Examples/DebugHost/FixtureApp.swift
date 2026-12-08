import SwiftUI

#if DEBUG
import VeykrethCore
import VeykrethUI

/// Owned test harness for the integration, separate from the inspector library.
@MainActor
private final class FixtureWallet: ObservableObject {
    @Published private(set) var coins: Int64 = 20
    private var revision: UInt64 = 0

    lazy var inspector: DebugHost = {
        let host = DebugHost()
        do {
            try host.register("coins", range: 0...1000, read: { [weak self] in
                guard let self else { return DebugReading(value: -1, revision: 0) }
                return DebugReading(value: self.coins, revision: self.revision)
            }, write: { [weak self] expected, newCoins in
                self?.update(expecting: expected, newCoins: newCoins) ?? false
            })
        } catch {
            preconditionFailure("Invalid static fixture registration: \(error)")
        }
        return host
    }()

    func award() { _ = update(expecting: revision, newCoins: coins + 5) }

    private func update(expecting expected: UInt64, newCoins: Int64) -> Bool {
        guard expected == revision, revision < .max, (0...1000).contains(newCoins) else { return false }
        revision += 1
        coins = newCoins
        return true
    }
}

@MainActor
private struct FixtureView: View {
    @StateObject private var wallet = FixtureWallet()

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                HStack {
                    Text("Game wallet")
                    Text(String(wallet.coins))
                        .accessibilityIdentifier("fixture.coins")
                    Spacer()
                    Button("Game earns 5") { wallet.award() }
                        .accessibilityIdentifier("fixture.award")
                }
                .padding()
                DebugHostInspector(host: wallet.inspector)
            }
        }
        .navigationViewStyle(.stack)
    }
}
#endif

@main @MainActor
struct DebugHostFixtureApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            FixtureView()
            #else
            Text("The debug inspector is not included in release builds.")
            #endif
        }
    }
}
