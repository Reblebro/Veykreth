# Verify the native Veykreth workbench

This check runs the SwiftUI app, not the standalone Safari workbench. It only
modifies values in Veykreth's own vehicle simulation.

On a Mac with Xcode, XcodeGen and an installed iPhone Simulator runtime:

1. From this directory, run `xcodegen generate` and open
   `VeykrethWorkbench.xcodeproj`.
2. Select the shared **VeykrethWorkbench** scheme and an iPhone simulator.
3. Choose **Product → Test**. The test launches the app, drives the vehicle,
   submits a value from the keyboard, freezes it while driving, then undoes
   both operator changes. Distance must keep its latest value.
4. Review the test result. In GitHub Actions, the **Native iPhone workbench**
   job attaches its XCTest result bundle when available.

A simulator pass does not produce an installable IPA or verify a physical
iPhone. For a device run, use your own signing team and a supported iPhone in
Xcode, then repeat the same interaction. Do not distribute credentials or
signing files.
