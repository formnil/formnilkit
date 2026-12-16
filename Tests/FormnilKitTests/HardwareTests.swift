import Testing
@testable import FormnilKit

@Test func conflictingOrMissingFanTelemetryCannotAnimate() throws {
    let layout = try #require(Machine(model: "Mac17,2", processor: "Apple M5").layout)
    #expect(layout.positionedRPM(count: 1, speeds: [0:0]) == 0)
    #expect(layout.positionedRPM(count: 1, speeds: [0:2200]) == 2200)
    #expect(layout.positionedRPM(count: nil, speeds: [0:2200]) == nil)
    #expect(layout.positionedRPM(count: 2, speeds: [0:2200]) == nil)
    #expect(layout.positionedRPM(count: 1, speeds: [1:2200]) == nil)
    #expect(layout.positionedRPM(count: 1, speeds: [0:2200, 1:0]) == nil)
}

@Test func directUSBRequiresTheVerifiedRoute() {
    func socket(_ number: Int, _ ordinal: Int, _ id: UInt32, _ node: String, _ label: String,
                model: String = "Mac17,2", os: String = "27.2.1", child: UInt32? = nil) -> Socket? {
        Machine(model: model, processor: "Apple M5").directUSB2Socket(
            osVersion: os, portNumber: number, ordinal: ordinal, hostLocation: id,
            deviceLocation: child ?? id, controller: node, firmwareLocation: label)
    }
    #expect(socket(1, 1, 0x00100000, "hpm0", "left-front") == .leftFront)
    #expect(socket(2, 2, 0x01100000, "hpm1", "left-rear") == .leftRear)
    #expect(socket(4, 3, 0x03100000, "hpm3", "right") == .right)
    #expect(socket(3, 3, 0x03100000, "hpm3", "right") == nil)
    #expect(socket(4, 3, 0x03100000, "hpm3", "left-front") == nil)
    #expect(socket(4, 3, 0x03100000, "hpm3", "right", model: "Mac17,9") == nil)
    #expect(socket(4, 3, 0x03100000, "hpm3", "right", os: "27.3") == nil)
    #expect(socket(4, 3, 0x03100000, "hpm3", "right", child: 0x03110000) == nil)
}
