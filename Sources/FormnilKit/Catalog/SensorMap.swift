public enum TemperatureZone: String, CaseIterable, Sendable {
    case cpu = "CPU", gpu = "GPU", memory = "Memory", battery = "Battery", storage = "Storage"
    case power = "Power management", soc = "System chip", neural = "Neural Engine", camera = "Image processor"
    case left = "Left air", right = "Right air", wifi = "Wi-Fi", pipe = "Heat pipe"
    case unassigned = "Unknown"
}

public struct SensorMap: Sendable {
    public let sources: [String: Source]
    public let keys: [TemperatureZone: [String]]
    private let zones: [String: TemperatureZone]

    /// Returns the component assigned to an exact, case-sensitive SMC key.
    public func zone(for key: String) -> TemperatureZone? { zones[key] }

    init(_ entries: [(Source, [TemperatureZone: [String]])]) {
        var grouped: [TemperatureZone: [String]] = [:]
        var mapping: [String: TemperatureZone] = [:]
        var sources: [String: Source] = [:]
        for (origin, zones) in entries {
            for (zone, ids) in zones {
                for id in ids {
                    precondition(sources[id] == nil, "Duplicate sensor mapping")
                    mapping[id] = zone
                    sources[id] = origin
                    grouped[zone, default: []].append(id)
                }
            }
        }
        self.zones = mapping
        self.keys = grouped
        self.sources = sources
    }
}
