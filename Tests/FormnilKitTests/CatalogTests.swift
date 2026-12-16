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

@Test func m5CatalogMatchesMeasuredWorkloadContrasts() throws {
    let m5 = Machine(model: "Mac17,2", processor: "Apple M5")
    let report = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Tools/Mac17-2.md")
    let text = try String(contentsOf: report, encoding: .utf8)
    var seen = Set<String>()
    for row in text.components(separatedBy: "\n") where row.hasPrefix("| T") {
        let cells = row.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        try #require(cells.count == 10)
        let key = cells[0]
        #expect(seen.insert(key).inserted)
        let rises = cells[1...8].compactMap { Double($0) }
        try #require(rises.count == 8)
        let cpu = rises.prefix(4)
        let gpu = rises.suffix(2)
        let zone: TemperatureZone?
        if key.hasPrefix("Tg") {
            zone = gpu.min()! >= 6 && gpu.min()! - rises.prefix(6).max()! >= 4 ? .gpu : nil
        } else {
            zone = cpu.min()! >= 6 && cpu.min()! - gpu.max()! >= 4 ? .cpu : nil
        }
        #expect(cells[9] == (zone?.rawValue.lowercased() ?? "unknown"))
        if let zone {
            #expect(m5.sensors?.zone(for: key) == zone)
            #expect(m5.source(for: key) == .formnilM5)
        } else {
            #expect(m5.evidence(for: key) != .verified)
        }
    }
    #expect(seen.count == 41)
    let sources = try #require(m5.sensors?.sources)
    #expect(sources.filter { $0.value == .formnilM5 }.keys.allSatisfy(seen.contains))
}

@Test func efficiencyAssociationsRequireAllSixPulsesAndStayOutOfPeaks() throws {
    let m5 = Machine(model: "Mac17,2", processor: "Apple M5")
    let other = Machine(model: "Mac17,2", processor: "Apple M5 Pro")
    let report = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent(SensorMap.Source.m5Efficiency.rawValue)
    let text = try String(contentsOf: report, encoding: .utf8)
    let rows = text.components(separatedBy: "\n").filter { $0.hasPrefix("| ") }
        .map { $0.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) } }
    let controls = rows.filter { $0.count == 7 && $0.last == "yes" }.compactMap { Double($0[5]) }
    try #require(controls.count == 6)
    let expected = ["Te04", "Te08", "Te0C"]
    var seen = Set<String>()
    for cells in rows where cells.count == 8 && cells[0].hasPrefix("T") {
        let key = cells[0]
        #expect(seen.insert(key).inserted)
        let rises = cells[1...6].compactMap { Double($0) }
        try #require(rises.count == 6)
        let hits = zip(rises, controls).filter { $0.0 >= 1 && $0.0 - $0.1 >= 0.8 }.count
        #expect(hits == Int(cells[7]))
        #expect(other.evidence(for: key) == .unknown)
        if expected.contains(key) {
            #expect(hits == 6)
            #expect(m5.source(for: key) == .m5Efficiency)
        } else {
            #expect(hits == 0)
            #expect(m5.evidence(for: key) == .unknown)
            #expect(m5.sensors?.zone(for: key) == nil)
        }
    }
    #expect(seen == Set(expected + ["Te0R", "Tp0p", "Tp0u", "Tp0y", "Tp12", "Tp16", "Tp1E"]))
}

@Test func coverageMatchesTheRelease() throws {
    let machines = Array(HardwareCatalog.fixStat.keys) + [HardwareCatalog.baseM5]
    #expect(HardwareCatalog.models.count == 64)
    #expect(Set(machines).count == 16)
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
