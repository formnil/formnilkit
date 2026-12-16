import Foundation
import Testing
@testable import FormnilKit

private struct Export: Decodable {
    struct Assignment: Decodable {
        let component: String
        let evidence: String
        let source: String
    }

    struct Configuration: Decodable {
        let model: String
        let processor: String
        let sensors: [String: Assignment]
    }

    struct Source: Decodable {
        let title: String
        let reference: String
    }

    let schemaVersion: Int
    let machines: [Configuration]
    let sources: [String: Source]
    let licenses: [String]
}

@Test func exportMatchesSwiftLookups() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
    let data = try Data(contentsOf: root.appendingPathComponent("Data/sensors.json"))
    let catalog = try JSONDecoder().decode(Export.self, from: data)
    #expect(catalog.schemaVersion == 1)
    let licenses = try ["LICENSE", "FixStat-LICENSE.txt"].map {
        try String(contentsOf: root.appendingPathComponent($0), encoding: .utf8)
    }
    #expect(catalog.licenses == licenses)
    var seen = Set<Machine>()
    var used = Set<String>()
    for entry in catalog.machines {
        let machine = Machine(model: entry.model, processor: entry.processor)
        let inserted = seen.insert(machine).inserted
        #expect(inserted)
        let map = try #require(machine.sensors)
        #expect(Set(entry.sensors.keys) == Set(map.sources.keys))
        for (key, assignment) in entry.sensors {
            let zone = try #require(map.zone(for: key))
            let source = try #require(machine.source(for: key))
            let record = try #require(catalog.sources[assignment.source])
            #expect(assignment.component == String(describing: zone))
            #expect(assignment.evidence == machine.evidence(for: key).rawValue.lowercased())
            #expect(assignment.source == String(describing: source))
            #expect(record.title == source.title)
            #expect(record.reference == source.rawValue)
            used.insert(assignment.source)
        }
    }
    #expect(seen == Set(HardwareCatalog.sensorMaps.keys))
    #expect(used == Set(catalog.sources.keys))
}
