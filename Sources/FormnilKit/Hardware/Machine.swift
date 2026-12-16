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

    public var layout: Layout? { HardwareCatalog.layouts[self] }
}
