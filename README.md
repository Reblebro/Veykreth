# Veykreth
**Omnivareth | Authority beneath the surface.**

Version: 0.4.0-alpha (mobile recovery and verification checkpoint).
Executive authority: Owner. Project lead and sole development role: John.

## Mission
A lightweight native runtime inspection framework for explicitly exposed state in owned or authorized host applications. No process attachment, arbitrary memory access, third-party injection, entitlement changes or network service manipulation.

## Blueprint
| Component | Responsibility | Owner |
| --- | --- | --- |
| Registry | Typed, explicitly registered integers and ranges | Host application |
| Editor | Validated operator changes | VeykrethCore |
| Freeze | Gate writes through the registry while frozen | VeykrethCore |
| Recovery | Bounded undo with state comparison and audit | VeykrethCore |
| Workshop | Independently owned vehicle simulation | VeykrethCore |
| Native UI | Live values, editing, freeze, undo and recent history | VeykrethUI |
| Workbench | Native demo on Apple platforms; console demo on Linux | VeykrethWorkbench |

Information flow: host registers state -> registry provides snapshot -> operator edits or freezes -> host reads and writes through registry -> audit records accepted changes. All access must be serialized by the host. Native undo restores only the edited property and rejects old value edits after a host change. It is not a transaction history or a concurrency guarantee.

## Build and verify
Requires Swift 5.9 or later. No third-party runtime dependencies.

```sh
swift test
swift run VeykrethWorkbench
```

Linux verification with Swift 6.2.1: 12 XCTest cases passed, zero failures.
Workbench output:
```text
After drive: energy=90, distance=20
Frozen drive: energy=100, distance=40
Recovered energy: 90
```

On macOS the workbench uses SwiftUI. The iOS 15+ example project specification is in Examples/iOS/project.yml. On a Mac with Xcode and XcodeGen installed, generate the project using:
```sh
cd Examples/iOS
xcodegen generate
open VeykrethWorkbench.xcodeproj
```
Select a simulator or your own signing team and device in Xcode. The project specification, Apple SDK build, UI, device installation and signing have not yet been verified.

## Milestones
1. v0.1: bounded Int64 registry, range validation, freeze, undo, audit and unit tests.
2. v0.2: SwiftUI inspector source, independently controlled vehicle workbench, iOS project specification and four new core tests. Apple build and additional types pending.
3. v0.3: debug-only host integration, explicit capabilities, lifecycle tests.
4. v0.4: signed own-app iPhone test, performance and compatibility measurements.
5. v1.0: stable authorized SDK, documentation and reproducible builds.

## Current limitations
Only registered Int64 values. No persistent audit, external app support or shipped iOS application. Freeze affects writes routed through the registry only. Host state must use the registry as its source of truth. Undo is bounded; a host value change marks earlier edits of that value stale, even if the value later returns to the same number. A stale undo is discarded and reports an error. The demo UI serializes operations on the main actor; the registry is not independently thread-safe. No license chosen yet. Car Evolve is not integrated.

## Mobile workbench (v0.3)
`docs/index.html` is a standalone mobile-oriented HTML workbench for a self-contained vehicle simulation. No external app connection, account or runtime dependencies. Serve only the docs directory on a trusted local network using `python3 -m http.server 8766 --directory docs` and open the laptop's LAN address with port 8766 in Safari. Alternatively enable GitHub Pages for main /docs in repository settings. Pages deployment is not verified.

Node.js 22: 13/13 runtime logic checks passed (initial state, driving, editing, freezing, recovery, bounds, invalid field and fractional input, stale history invalidation, audit isolation and limits). Browser and physical iPhone tests were unavailable; the native Swift targets have not changed in this update. Undo history is cleared after host state changes in the web workbench, and session state is lost on reload. Audit export is implemented but not browser-tested.

## Mobile workbench v0.4
- Field-specific undo preserves unrelated vehicle progress. Host writes invalidate older value edits for that field, including changes that later return to their original value.
- Browser-local session recovery saves simulation values and freeze flags; audit and undo history remain session-only. The saved session is validated before use. No migration from v0.3 is necessary because it did not persist sessions.
- Built-in Run self-test runs 18 independent checks without modifying the active simulation.
- Verification: all 18 checks passed by executing the published JavaScript in a V8 environment; four additional simulated DOM interaction checks passed (freeze/drive/undo, reload/input recovery, self-test button, reset persistence). No real Safari or physical iPhone test of v0.4 yet.
- The native Swift code and John’s simulator branch were left unchanged. Native device signing and Car Evolve integration remain outside this release. The page only operates on its own simulation.

To update an existing local copy, download `docs/index.html` from main into the directory already served by your local HTTP server, then reload the page. No new dependencies or server restart required.

## Native recovery checkpoint
Four additional regression tests passed on Linux with Swift 6.2.1 (16/16 native tests total). Native undo now preserves live value changes when reversing a freeze toggle, detects intervening host changes, discards stale undo entries without blocking older unrelated edits, and preserves undo for no-op writes. The workbench console demo still passes. No changes to the mobile web build or the separate iOS simulator branch. Physical iPhone installation and external game integration are not verified or implemented.
