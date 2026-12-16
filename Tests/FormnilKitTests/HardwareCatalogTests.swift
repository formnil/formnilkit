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

@Test func m5WiFiIsDocumentedOnlyForTheMeasuredConfiguration() throws {
    let m5 = Machine(model: "Mac17,2", processor: "Apple M5")
    #expect(m5.source(for: "TW0P") == .m5WiFi)
    #expect(m5.sensors?.keys[.wifi] == ["TW0P"])
    let report = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Tools/Mac17-2-peripherals.md")
    let text = try String(contentsOf: report, encoding: .utf8)
    let trials = text.components(separatedBy: "\n").filter { $0.hasPrefix("| ") && $0.contains("MB/s") }
    try #require(trials.count == 2)
    for trial in trials {
        let cells = trial.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        try #require(cells.count == 10)
        let rise = try #require(Double(cells[6]))
        let relativeRise = try #require(Double(cells[8]))
        let relativeFall = try #require(Double(cells[9]))
        #expect(rise >= 1.5 && relativeRise >= 1 && relativeFall >= 0.5)
    }
}
