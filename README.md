# Veykreth
**Omnivareth | Authority beneath the surface.**

Version: 0.2.0-alpha (development checkpoint).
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

Information flow: host registers state -> registry provides snapshot -> operator edits or freezes -> host reads and writes through registry -> audit records accepted changes. All access must be serialized by the host. Undo refuses a state that differs from the recorded post-edit state; it is not a transaction history or a concurrency guarantee.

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
Only registered Int64 values. No persistent audit, external app support or shipped iOS application. Freeze affects writes routed through the registry only. Host state must use the registry as its source of truth. Undo is bounded and checks state equality rather than a monotonic revision; ABA changes are not detected. The demo UI serializes operations on the main actor; the registry is not independently thread-safe. No license chosen yet. Car Evolve is not integrated.
