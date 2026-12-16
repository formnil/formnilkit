import Testing
@testable import FormnilKit

@Test(arguments: Array(HardwareCatalog.sensorMaps.keys))
func requiresExactConfiguration(_ machine: Machine) throws {
    let map = try #require(machine.sensors)
    let wrongChip = Machine(model: machine.model, processor: "unknown")
    let wrongModel = Machine(model: "unknown", processor: machine.processor)
    for other in [wrongChip, wrongModel] {
        #expect(other.sensors == nil)
        #expect(other.layout == nil)
        for key in map.sources.keys {
            #expect(other.evidence(for: key) == .unknown)
        }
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

@Test func coverageMatchesTheRelease() throws {
    let machines = HardwareCatalog.sensorMaps.keys
    #expect(HardwareCatalog.models.count == 64)
    #expect(machines.count == 16)
    var verified = 0
    var documented = 0
    for machine in machines {
        #expect(HardwareCatalog.models[machine.model] != nil)
        let map = try #require(machine.sensors)
        for (zone, keys) in map.keys {
            for key in keys {
                #expect(map.zone(for: key) == zone)
                switch machine.evidence(for: key) {
                case .verified: verified += 1
                case .documented: documented += 1
                case .unknown: Issue.record("Missing evidence for \(key)")
                }
            }
        }
    }
    #expect(verified == 195)
    #expect(documented == 48)
}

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
