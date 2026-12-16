import Foundation
import Testing
@testable import FormnilKit

private func report(_ source: SensorMap.Source) throws -> String {
    let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let path = try #require(source.rawValue.split(separator: "#").first)
    return try String(contentsOf: root.appendingPathComponent(String(path)), encoding: .utf8)
}

@Test func m5CatalogMatchesMeasuredWorkloadContrasts() throws {
    let m5 = Machine(model: "Mac17,2", processor: "Apple M5")
    let text = try report(.formnilM5)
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
    let text = try report(.m5Efficiency)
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

@Test func m5WiFiIsDocumentedOnlyForTheMeasuredConfiguration() throws {
    let m5 = Machine(model: "Mac17,2", processor: "Apple M5")
    #expect(m5.source(for: "TW0P") == .m5WiFi)
    #expect(m5.sensors?.keys[.wifi] == ["TW0P"])
    let text = try report(.m5WiFi)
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
