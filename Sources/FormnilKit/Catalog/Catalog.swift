public enum HardwareCatalog {
    /// SMC assignments are scoped to the exact model and processor pair.
    static let sensorMaps = fixStat.merging(measurements) { _, _ in
        preconditionFailure("Multiple sensor maps for the same configuration")
    }

    public static func sensors(for machine: Machine) -> SensorMap? {
        sensorMaps[machine]
    }
}
