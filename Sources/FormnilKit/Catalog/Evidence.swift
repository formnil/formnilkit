extension SensorMap {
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
            case .formnilM5: "CPU and GPU workload comparison"
            case .m5Efficiency: "Efficiency cluster workload comparison"
            case .fixStatEstimate: "FixStat · estimated association"
            case .m5Battery: "Battery gauge comparison"
            case .m5WiFi: "Wi-Fi transfer measurements"
            case .m5Storage: "Storage read comparison"
            }
        }
    }
}
