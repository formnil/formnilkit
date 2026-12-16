public struct Machine: Hashable, Sendable {
    public let model: String
    public let processor: String

    public init(model: String, processor: String) {
        self.model = model
        self.processor = processor
    }

    public var sensors: SensorMap? { HardwareCatalog.sensors(for: self) }
    public enum Evidence: String, Sendable {
        case verified = "Verified"
        case documented = "Documented"
        case unknown = "Unknown"
    }

    /// Evidence applies to the component label, never to a physical core or location.
    public func evidence(for key: String) -> Evidence {
        source(for: key)?.evidence ?? .unknown
    }

    public func source(for key: String) -> SensorMap.Source? {
        if HardwareCatalog.hidZone(key) != nil { return .macOS }
        return sensors?.sources[key]
    }

    public var layout: Layout? { self == HardwareCatalog.baseM5 ? .m5Pro14 : nil }
}

public enum Layout: Sendable {
    case m5Pro14

    public var reference: String { "https://support.apple.com/en-us/123173" }

    /// Match a speed to a position only when the controller confirms one fan.
    public func positionedRPM(count: Int?, speeds: [Int: Int]) -> Int? {
        guard count == 1, speeds.count == 1 else { return nil }
        return speeds[0]
    }
}

public enum TemperatureZone: String, CaseIterable, Sendable {
    case cpu = "CPU", gpu = "GPU", memory = "Memory", battery = "Battery", storage = "Storage"
    case power = "Power management", soc = "System chip", neural = "Neural Engine", camera = "Image processor"
    case left = "Left air", right = "Right air", wifi = "Wi-Fi", pipe = "Heat pipe"
    case unassigned = "Unknown"
}

public struct SensorMap: Sendable {
    public enum Source: String, Sendable {
        case macOS = "macOS sensor name"
        case fixStat = "https://github.com/Lapsely/fixstat/blob/aee32274cb92484bdd16bf621474d8a1b653498a/SensorMaps/sensor-map.json"
        case fixStatEstimate = "https://github.com/Lapsely/fixstat/blob/aee32274cb92484bdd16bf621474d8a1b653498a/SensorMaps/sensor-map.json#estimated"
        case m5Battery = "Tools/Mac17-2-peripherals.md#battery"
        case m5WiFi = "Tools/Mac17-2-peripherals.md#wi-fi"
        case m5Storage = "Tools/Mac17-2-peripherals.md#storage"
        case formnilM5 = "Tools/Mac17-2.md"
        case m5Efficiency = "Tools/Mac17-2-efficiency.md"

        public var evidence: Machine.Evidence {
            switch self {
            case .fixStat, .formnilM5, .macOS, .m5Battery: .verified
            case .fixStatEstimate, .m5Storage, .m5WiFi, .m5Efficiency: .documented
            }
        }

        public var title: String {
            switch self {
            case .macOS: rawValue
            case .fixStat: "FixStat load test"
            case .formnilM5: "FORMNIL M5 workload test"
            case .m5Efficiency: "FORMNIL M5 · responded in 6 of 6 efficiency trials"
            case .fixStatEstimate: "FixStat · estimated association"
            case .m5Battery: "FORMNIL M5 · battery gauge comparison"
            case .m5WiFi: "FORMNIL M5 · rose 2.61 °C and 2.82 °C during local Wi-Fi uploads"
            case .m5Storage: "FORMNIL M5 · cached and uncached SSD reads"
            }
        }
    }
    private let zones: [String: TemperatureZone]

    /// Returns the component assigned to an exact, case-sensitive SMC key.
    public func zone(for key: String) -> TemperatureZone? { zones[key] }
    public let sources: [String: Source]
    public let keys: [TemperatureZone: [String]]

    init(source: Source, keys: [TemperatureZone: [String]],
         estimates: [TemperatureZone: [String]] = [:],
         associations: [(Source, [TemperatureZone: [String]])] = []) {
        var grouped: [TemperatureZone: [String]] = [:]
        var mapping: [String: TemperatureZone] = [:]
        var sources: [String: Source] = [:]
        for (origin, zones) in [(source, keys), (.fixStatEstimate, estimates)] + associations {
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

public enum HardwareCatalog {
    static let baseM5 = Machine(model: "Mac17,2", processor: "Apple M5")

    // Observed on the base 14-inch M5. These are zone associations only.
    private static let m5 = SensorMap(source: .formnilM5, keys: [
        .cpu: ["Tp00", "Tp04", "Tp0C", "Tp0G", "Tp0O", "Tp0R", "Tp0X", "Tp0a"],
        .gpu: ["Tg04", "Tg0C", "Tg0G", "Tg0K", "Tg0O", "Tg0R", "Tg0U", "Tg0X",
               "Tg0d", "Tg0g", "Tg0j", "Tg0m", "Tg0p", "Tg12", "Tg16", "Tg1A",
               "Tg1I", "Tg1M", "Tg1Y", "Tg1c", "Tg1g", "Tg1o", "Tg1s"],
    ], associations: [
        (.m5Efficiency, [.cpu: ["Te04", "Te08", "Te0C"]]),
        (.m5Battery, [.battery: ["TB1T", "TB2T"]]),
        (.m5Storage, [.storage: ["TH0x"]]),
        (.m5WiFi, [.wifi: ["TW0P"]])
    ])

    public static func sensors(for machine: Machine) -> SensorMap? {
        machine == baseM5 ? m5 : fixStat[machine]
    }

    /// Only accept a complete, self-describing temperature service name.
    public static func hidZone(_ name: String) -> TemperatureZone? {
        if name == "gas gauge battery" { return .battery }
        func numbered(_ prefix: String, suffix: String = "") -> Bool {
            guard name.hasPrefix(prefix), name.hasSuffix(suffix) else { return false }
            let digits = name.dropFirst(prefix.count).dropLast(suffix.count)
            return !digits.isEmpty && digits.utf8.allSatisfy { (48...57).contains($0) }
        }
        if numbered("NAND CH", suffix: " temp") { return .storage }
        if numbered("PMU tdev") || numbered("PMU tdie") || numbered("PMU2 tdev") ||
            numbered("PMU2 tdie") || numbered("PMGR SOC Die Temp Sensor") { return .power }
        if numbered("SOC MTR Temp Sensor") { return .soc }
        if numbered("ANE MTR Temp Sensor") { return .neural }
        if numbered("ISP MTR Temp Sensor") { return .camera }
        if numbered("GPU MTR Temp Sensor") { return .gpu }
        if numbered("pACC MTR Temp Sensor") || numbered("eACC MTR Temp Sensor") { return .cpu }
        return nil
    }
}
