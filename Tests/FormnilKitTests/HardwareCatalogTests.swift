import Foundation
import Testing
@testable import FormnilKit

@Test func evidenceIsSpecificToTheConfiguration() {
    let air = Machine(model: "Mac14,2", processor: "Apple M2")
    let pro = Machine(model: "Mac14,7", processor: "Apple M2")
    #expect(air.evidence(for: "TH0x") == .verified)
    #expect(pro.evidence(for: "TH0x") == .documented)
    for id in HardwareCatalog.models.keys {
        let unknown = Machine(model: id, processor: "")
        #expect(unknown.evidence(for: "TH0x") == .unknown)
        #expect(unknown.evidence(for: "Te04") == .unknown)
        #expect(unknown.evidence(for: "NAND CH0 temp") == .verified)
    }
}

@Test func recognizeTemperatureFamiliesWithoutGuessingCalibration() {
    #expect(HardwareCatalog.hidZone("PMU2 tdie4") == .power)
    #expect(HardwareCatalog.hidZone("PMU tdev2") == .power)
    #expect(HardwareCatalog.hidZone("NAND CH0 temp") == .storage)
    #expect(HardwareCatalog.hidZone("gas gauge battery") == .battery)
    #expect(HardwareCatalog.hidZone("PMU tcal") == nil)
    #expect(HardwareCatalog.hidZone("unknown") == nil)
}
