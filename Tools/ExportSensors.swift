import Foundation

// Wire identifiers are independent of the display labels in the Swift API.
private extension TemperatureZone {
    var identifier: String {
        switch self {
        case .cpu: "cpu"
        case .gpu: "gpu"
        case .memory: "memory"
        case .battery: "battery"
        case .storage: "storage"
        case .power: "power"
        case .soc: "soc"
        case .neural: "neural"
        case .camera: "camera"
        case .left: "left"
        case .right: "right"
        case .wifi: "wifi"
        case .pipe: "pipe"
        case .unassigned: preconditionFailure("Only assigned keys belong in the export")
        }
    }
}

private extension SensorMap.Source {
    var identifier: String {
        switch self {
        case .fixStat: "fixStat"
        case .fixStatEstimate: "fixStatEstimate"
        case .formnilM5: "formnilM5"
        case .m5Efficiency: "m5Efficiency"
        case .m5Battery: "m5Battery"
        case .m5Storage: "m5Storage"
        case .m5WiFi: "m5WiFi"
        case .macOS: preconditionFailure("HID names are separate from SMC keys")
        }
    }
}

enum SensorExport {
    private typealias Object = [String: Any]
    private static let version = 1

    static func write() throws {
        var sources = [String: SensorMap.Source]()
        let machines: [Object] = HardwareCatalog.sensorMaps.keys.sorted {
            ($0.model, $0.processor) < ($1.model, $1.processor)
        }.map { machine in
            let map = HardwareCatalog.sensorMaps[machine]!
            var sensors = [String: Object]()
            for (key, source) in map.sources {
                let id = source.identifier
                precondition(sources[id] == nil || sources[id] == source, "Duplicate source ID")
                sources[id] = source
                sensors[key] = [
                    "component": map.zone(for: key)!.identifier,
                    "evidence": source.evidence.rawValue.lowercased(),
                    "source": id
                ]
            }
            return ["model": machine.model, "processor": machine.processor, "sensors": sensors]
        }
        let registry = sources.mapValues { source in
            ["title": source.title, "reference": source.rawValue]
        }
        let licenses = try ["LICENSE", "FixStat-LICENSE.txt"].map {
            try String(contentsOfFile: $0, encoding: .utf8)
        }
        let catalog: Object = ["schemaVersion": version, "machines": machines,
                               "sources": registry, "licenses": licenses]
        try write(catalog, to: "Data/sensors.json")
        try write(schema(sources), to: "Data/sensors.schema.json")
    }

    private static func write(_ value: Object, to path: String) throws {
        var data = try JSONSerialization.data(withJSONObject: value,
            options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        data.append(0x0a)
        try data.write(to: URL(fileURLWithPath: path), options: .atomic)
    }

    private static func schema(_ sources: [String: SensorMap.Source]) -> Object {
        func object(_ fields: Object) -> Object {
            ["type": "object", "properties": fields, "required": fields.keys.sorted(),
             "additionalProperties": false]
        }
        let text: Object = ["type": "string", "minLength": 1]
        let components = TemperatureZone.allCases.filter { $0 != .unassigned }.map(\.identifier)
        let groups = Dictionary(grouping: sources.keys, by: { sources[$0]!.evidence.rawValue.lowercased() })
        // Couple each source to its evidence level to reject upgraded estimates.
        let alternatives: [Object] = groups.keys.sorted().map { level in
            object(["component": ["enum": components], "evidence": ["const": level],
                    "source": ["enum": groups[level]!.sorted()]])
        }
        let sensors: Object = [
            "type": "object", "minProperties": 1,
            "propertyNames": ["pattern": "^T[A-Za-z0-9]{3}$", "maxLength": 4],
            "additionalProperties": ["oneOf": alternatives]
        ]
        let machine = object(["model": text, "processor": text, "sensors": sensors])
        let registry: Object = [
            "type": "object", "required": sources.keys.sorted(),
            "propertyNames": ["enum": sources.keys.sorted()],
            "additionalProperties": object(["title": text, "reference": text])
        ]
        var root = object([
            "schemaVersion": ["const": version],
            "machines": ["type": "array", "items": machine, "minItems": 1, "uniqueItems": true],
            "sources": registry,
            "licenses": ["type": "array", "items": text, "minItems": 2, "uniqueItems": true]
        ])
        root["$schema"] = "https://json-schema.org/draft/2020-12/schema"
        root["title"] = "FormnilKit SMC sensor catalog"
        return root
    }
}
