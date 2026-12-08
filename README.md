# Veykreth
**Omnivareth | Authority beneath the surface.**

Version: 0.1.0-alpha (development checkpoint).
Executive authority: Owner. Project lead and sole development role: John.

## Mission
A lightweight native runtime inspection framework for explicitly exposed state in owned or authorized host applications. No process attachment, arbitrary memory access, third-party injection, entitlement changes or network service manipulation.

## Blueprint
| Component | Responsibility | Owner |
| --- | --- | --- |
| Registry | Typed, explicitly registered values and ranges | Host application |
| Editor | Validated operator changes | VeykrethCore |
| Freeze | Gate writes through the registry while frozen | VeykrethCore |
| Recovery | Bounded undo with state comparison and audit | VeykrethCore |
| Demo | Exercise an independently controlled simulation | VeykrethDemo |
| Native UI | In-app inspection panel | Planned |

Information flow: host registers state -> registry provides snapshot -> operator edits or freezes -> host reads and writes through registry -> audit records accepted changes. All access must be serialized by the host. Undo refuses a state that differs from the recorded post-edit state; it is not a transaction history or a concurrency guarantee.

## Build
Requires Swift 5.9 or later. No third-party dependencies.

```sh
swift test
swift run VeykrethDemo
```

Core targets iOS 15+ and macOS 12+; Linux core and demo tested with Swift 6.2.1. Apple platform compilation, UI, device installation and signing have not yet been tested.

## Milestones
1. v0.1: bounded Int64 registry, range validation, freeze, undo, audit, controlled demo and unit tests.
2. v0.2: native in-app SwiftUI inspector, serialized access and more value types.
3. v0.3: debug-only host integration, explicit capabilities, lifecycle tests.
4. v0.4: signed own-app iPhone test, performance and compatibility measurements.
5. v1.0: stable authorized SDK, documentation and reproducible builds.

## Current limitations
Only registered Int64 values. No graphical interface, persistent audit, external app support or shipped iOS application. Freeze affects writes routed through the registry only. Host state must use the registry as its source of truth. Undo is bounded and checks state equality rather than a monotonic revision; ABA changes are not detected. No license chosen yet.

Local verification: 8 XCTest cases passed; demo changed 100 to 500, blocked a host write while frozen, and recovered 100 through undo.
