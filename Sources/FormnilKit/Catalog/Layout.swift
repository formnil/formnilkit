public enum Layout: Sendable {
    /// Single-fan 14-inch MacBook Pro with the base M5.
    case m5Pro14

    public var reference: String { "https://support.apple.com/en-us/123173" }

    /// Match a speed to a position only when the controller confirms one fan.
    public func positionedRPM(count: Int?, speeds: [Int: Int]) -> Int? {
        guard count == 1, speeds.count == 1 else { return nil }
        return speeds[0]
    }
}
