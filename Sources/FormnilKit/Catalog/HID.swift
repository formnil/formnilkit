extension HardwareCatalog {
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
