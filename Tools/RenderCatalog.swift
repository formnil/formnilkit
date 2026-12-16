import Foundation

/// Render from the actual lookup tables so a catalog update never needs a second sensor list.
@main
enum RenderCatalog {
    static func main() throws {
        let path = URL(fileURLWithPath: "CATALOG.md")
        let document = try String(contentsOf: path, encoding: .utf8)
        let start = "<!-- catalog:start -->"
        let end = "<!-- catalog:end -->"
        guard let first = document.range(of: start),
              let last = document.range(of: end), first.upperBound < last.lowerBound else {
            fatalError("Missing catalog markers in CATALOG.md")
        }
        let updated = document[..<first.upperBound] + "\n\n" + render() + "\n\n" + document[last.lowerBound...]
        try String(updated).write(to: path, atomically: true, encoding: .utf8)
        try SensorExport.write()
    }

    static func render() -> String {
        let maps = HardwareCatalog.sensorMaps
        let machines = maps.keys.sorted { a, b in
            let left = [name(a), a.processor, a.model]
            let right = [name(b), b.processor, b.model]
            return left.lexicographicallyPrecedes(right)
        }
        precondition(Set(machines.map(anchor)).count == machines.count, "Duplicate catalog link")
        let sources = maps.values.flatMap { $0.sources.values }
        let verified = sources.filter { $0.evidence == .verified }.count
        let documented = sources.filter { $0.evidence == .documented }.count
        let imported = sources.filter { $0 == .fixStat }.count
        let estimates = sources.filter { $0 == .fixStatEstimate }.count
        var lines = [
            "**\(machines.count) configurations** · \(verified) verified assignments · \(documented) documented assignments",
            "",
            "[FixStat](THIRD_PARTY_NOTICES.md) supplies \(imported) of the \(verified) verified assignments and \(estimates) of the \(documented) documented assignments. See [measurement reports](#evidence) for the remaining entries.",
            "",
            "| Mac | Processor | Model ID | Verified | Documented |",
            "| --- | --- | --- | ---: | ---: |",
        ]
        for machine in machines {
            let entries = maps[machine]!.sources.values
            let count = entries.filter { $0.evidence == .verified }.count
            let link = "[\(name(machine))](#\(anchor(machine)))"
            lines.append("| \(link) | \(machine.processor) | `\(machine.model)` | \(count) | \(entries.filter { $0.evidence == .documented }.count) |")
        }

        for machine in machines {
            let map = maps[machine]!
            lines += ["", "<a name=\"\(anchor(machine))\"></a>", "",
                      "### \(name(machine)) · \(machine.processor)", "",
                      "`\(machine.model)` · [All models](#sensor-mappings)", "",
                      "| Component | Verified | Documented |", "| --- | --- | --- |"]
            for zone in TemperatureZone.allCases {
                guard let keys = map.keys[zone] else { continue }
                func column(_ level: Machine.Evidence) -> String {
                    let matches = keys.filter { machine.evidence(for: $0) == level }
                    return matches.isEmpty ? "—" : matches.sorted().map { "`\($0)`" }.joined(separator: " ")
                }
                lines.append("| \(zone.rawValue) | \(column(.verified)) | \(column(.documented)) |")
            }
        }
        return lines.joined(separator: "\n")
    }

    static func name(_ machine: Machine) -> String {
        guard let identity = HardwareCatalog.models[machine.model] else {
            preconditionFailure("Missing identity for \(machine.model)")
        }
        return identity.name
    }

    static func anchor(_ machine: Machine) -> String {
        let label = machine.model + "-" + machine.processor
        return label.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: "-")
    }
}
