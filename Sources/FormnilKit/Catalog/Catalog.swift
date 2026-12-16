public struct Machine: Hashable, Sendable {
    public let model: String
    public let processor: String

    public init(model: String, processor: String) {
        self.model = model
        self.processor = processor
    }
}

public enum HardwareCatalog {}
