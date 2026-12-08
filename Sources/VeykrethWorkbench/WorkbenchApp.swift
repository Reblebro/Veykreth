#if canImport(SwiftUI)
import SwiftUI
import VeykrethUI
@main @MainActor struct VeykrethWorkbench: App {
    var body: some Scene { WindowGroup { WorkshopView() } }
}
#else
import VeykrethCore
@main struct VeykrethWorkbench {
    static func main() throws {
        let host = try Workshop()
        try host.drive()
        print("After drive: energy=\(try host.state("energy").value), distance=\(try host.state("distance").value)")
        try host.edit("energy", to: 100)
        try host.freeze("energy", enabled: true)
        try host.drive()
        print("Frozen drive: energy=\(try host.state("energy").value), distance=\(try host.state("distance").value)")
        try host.undo()
        try host.undo()
        print("Recovered energy: \(try host.state("energy").value)")
    }
}
#endif
