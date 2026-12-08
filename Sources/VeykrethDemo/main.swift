import VeykrethCore

let registry = Registry()
do {
    try registry.register("demo.energy", value: 100, range: 0...1000)
    print("Veykreth v0.1.0-alpha | owned simulation")
    print("Initial:", try registry.state("demo.energy").value)
    try registry.edit("demo.energy", to: 500)
    try registry.freeze("demo.energy", enabled: true)
    let accepted = try registry.hostWrite("demo.energy", value: 450)
    print("Host write accepted:", accepted)
    print("Frozen:", try registry.state("demo.energy").value)
    try registry.undo()
    try registry.undo()
    print("Recovered:", try registry.state("demo.energy").value)
    print("Audit events:", registry.audit.count)
} catch {
    fatalError("Demo failed: \(error)")
}
