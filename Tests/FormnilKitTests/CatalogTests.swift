import Foundation
import Testing
@testable import FormnilKit

@Test func exactMatchRequiredForEverySMCMap() {
    let m5 = Machine(model: "Mac17,2", processor: "Apple M5")
    #expect(m5.source(for: "Tp00") == .formnilM5)
    #expect(m5.evidence(for: "Tp00") == .verified)
    #expect(m5.evidence(for: "Te04") == .documented)
    #expect(m5.evidence(for: "Tg00") == .unknown)
    #expect(m5.evidence(for: "gas gauge battery") == .verified)
    #expect(m5.sensors?.keys[.cpu]?.count == 11)
    #expect(m5.sensors?.keys[.gpu]?.count == 23)
    #expect(m5.sensors?.keys[.gpu]?.contains("Tg0O") == true)
    #expect(m5.sensors?.keys[.gpu]?.contains("Tg00") == false)
    #expect(m5.sensors?.keys[.unassigned] == nil)
    #expect(m5.evidence(for: "TW0P") == .documented)
    for machine in [Machine(model: "Mac17,2", processor: "Apple M5 Max"),
                    Machine(model: "Mac17,2", processor: ""),
                    Machine(model: "Mac17,9", processor: "Apple M5"),
                    Machine(model: "Mac99,1", processor: "Apple M2"),
                    Machine(model: "Mac14,2", processor: "Apple M2 Pro"),
                    Machine(model: "MacBookPro15,1", processor: "Intel"),
                    Machine(model: "", processor: "")] {
        #expect(machine.sensors == nil)
        #expect(machine.layout == nil)
    }
}

@Test func sameChipDoesNotShareKeysAndHIDNeverBecomesSMC() {
    let air = Machine(model: "Mac14,2", processor: "Apple M2").sensors
    let pro = Machine(model: "Mac14,7", processor: "Apple M2").sensors
    #expect(air?.sources["Tp01"] == .fixStat)
    #expect(air?.keys[.cpu]?.contains("Tp09") == false)
    #expect(pro?.keys[.cpu]?.contains("Tp09") == true)
    #expect(air?.keys[.storage] == ["TH0T", "TH0x"])
    #expect(pro?.sources["TH0x"] == .fixStatEstimate)
    #expect(Machine(model: "Mac15,12", processor: "Apple M3").sensors?.keys[.cpu] == nil)
    #expect(Machine(model: "MacBookAir10,1", processor: "Apple M1").sensors?.keys[.cpu] == nil)
    #expect(HardwareCatalog.hidZone("eACC MTR Temp Sensor0") == .cpu)
    for key in ["PMU tdev1x", "NAND CH temp", "NAND CH1 other", "gas gauge battery case", "GPU MTR Temp Sensor"] {
        #expect(HardwareCatalog.hidZone(key) == nil)
    }
}

@Test func conflictingOrMissingFanTelemetryCannotAnimate() throws {
    let layout = try #require(Machine(model: "Mac17,2", processor: "Apple M5").layout)
    #expect(layout.positionedRPM(count: 1, speeds: [0:0]) == 0)
    #expect(layout.positionedRPM(count: 1, speeds: [0:2200]) == 2200)
    #expect(layout.positionedRPM(count: nil, speeds: [0:2200]) == nil)
    #expect(layout.positionedRPM(count: 2, speeds: [0:2200]) == nil)
    #expect(layout.positionedRPM(count: 1, speeds: [1:2200]) == nil)
    #expect(layout.positionedRPM(count: 1, speeds: [0:2200, 1:0]) == nil)
}

@Test func validateEntireImportedCatalog() {
    #expect(HardwareCatalog.fixStat.count == 15)
    var verified = 0
    var documented = 0
    for (machine, map) in HardwareCatalog.fixStat {
        let keys = map.keys.values.flatMap { $0 }
        #expect(Set(keys).count == keys.count)
        #expect(keys.allSatisfy { $0.utf8.count == 4 })
        for key in keys {
            switch machine.evidence(for: key) {
            case .verified: verified += 1
            case .documented:
                #expect(machine.source(for: key) == .fixStatEstimate)
                #expect(["TB1T", "TB2T", "TH0x", "TW0P"].contains(key))
                documented += 1
            case .unknown: Issue.record("Missing source for \(machine.model) \(key)")
            }
        }
        #expect(machine.layout == nil)
        #expect(Machine(model: machine.model, processor: "unknown").sensors == nil)
    }
    #expect(verified == 162)
    #expect(documented == 43)
}
