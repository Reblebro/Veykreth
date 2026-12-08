# Veykreth debug host integration

Veykreth is an inspector. Delivery Sprint is a test fixture, not the product.

A game team links VeykrethCore into **its own debug build** and registers the
values it wants to expose. The game remains the source of truth and supplies
its own read and compare-and-write functions. Veykreth cannot discover hidden
fields, attach to another app, or change a server-owned balance. The host
bindings are excluded from SwiftPM release builds.

## Example: a game-owned test coin balance

The following example belongs inside the game that owns the wallet, not in a
different app. Keep both the integration and its controls out of retail builds.

```swift
#if DEBUG
import VeykrethCore

@MainActor
final class TestWallet {
    private(set) var coins: Int64 = 20
    private var revision: UInt64 = 0

    func current() -> DebugReading { .init(value: coins, revision: revision) }

    // The game must also advance this revision on every relevant gameplay change.
    func setFromInspector(expecting expected: UInt64, value: Int64) -> Bool {
        guard revision == expected, revision < .max, (0...10_000).contains(value)
        else { return false }
        guard value != coins else { return false }
        coins = value
        revision += 1
        return true
    }
}

@MainActor
func makeInspector(wallet: TestWallet) throws -> DebugHost {
    let inspector = DebugHost()
    try inspector.register("coins", range: 0...10_000, read: wallet.current,
                           write: wallet.setFromInspector)
    return inspector
}

// The host's UI reads a field, then writes against the exact revision it saw.
@MainActor
func applyCoinEdit(_ value: Int64, shown: DebugField, with inspector: DebugHost) throws {
    try inspector.edit(shown.id, to: value, expecting: shown.reading.revision)
}
#endif
```

Omit the write function to expose a read-only field. All callbacks run
synchronously on the main actor. Readers must not mutate the game. A writer
must reject a mismatched revision without making changes, and advance the
revision after an accepted mutation. On a stale revision, refresh the field
rather than retrying an old edit. The game can reject a change even within the
displayed range.

The inspector can undo the last inspector edit for a field only if its
revision is still current. Undo does not revert other fields. Audit events
are bounded and kept in memory. No network access, automatic polling, or
persistent audit storage is included.

Run `swift test` for the host-binding checks and `swift build -c release`
for the retail configuration. This library work is independent of iPhone
signing, packaging, and testing on a physical device.


## Put the live panel in the game

Link both VeykrethCore and VeykrethUI. Retain the registered DebugHost
alongside the game's own state and show this panel from the game's debug
menu. Keep the game active if you want to observe its changes while editing.

```swift
#if DEBUG
import VeykrethUI

// Inside a SwiftUI view whose host is the registered, game-owned DebugHost:
DebugHostInspector(host: host)
#endif
```

The panel displays fresh reads while visible. Polling does not overwrite
an in-progress edit or update the revision it started from. If the selected
value changes in gameplay, reload the live value before applying an edit.

## Run the iPhone fixture

On a Mac with Xcode and XcodeGen, generate the project from this directory
with xcodegen generate. Open VeykrethDebugHostFixture.xcodeproj and test the
shared VeykrethDebugHostFixture scheme on an iPhone simulator. The fixture
has an explicit game-wallet counter, and the UI test verifies that editing
changes that counter, game awards invalidate stale edits, and undo remains
local to the edited field. The fixture is not a second game or a tool for
attaching to existing iPhone apps. Simulator results do not establish device
signing or installation.
