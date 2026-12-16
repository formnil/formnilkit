// Standalone contributor tool. Run with swift Tools/SensorReport.swift --help.
import Foundation
import IOKit
import IOKit.ps

enum Encoding: String {
    case float = "flt "
    case fixed = "sp78"

    var size: Int { self == .float ? 4 : 2 }

    func temperature(_ bytes: [UInt8]) -> Double? {
        guard bytes.count == size else { return nil }
        let value: Double
        switch self {
        case .float:
            let bits = bytes.reversed().reduce(UInt32.zero) { ($0 << 8) | UInt32($1) }
            value = Double(Float(bitPattern: bits))
        case .fixed:
            value = Double(Int16(bitPattern: UInt16(bytes[0]) << 8 | UInt16(bytes[1]))) / 256
        }
        return (1...125).contains(value) ? value : nil
    }
}

struct Probe {
    let key: String
    let encoding: Encoding

    static func accepts(_ key: String) -> Bool {
        key.utf8.count == 4 && key.first == "T" && key.utf8.allSatisfy {
            (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0)
        }
    }
}

/// Read only the index, key metadata and supported temperature candidates.
/// AppleSMC uses an undocumented 80-byte message. Fail closed on unexpected replies.
final class Controller {
    private var port: io_connect_t = 0
    private enum Operation: UInt8 { case read = 5, index = 8, info = 9 }

    init?() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard IOServiceOpen(service, mach_task_self_, 0, &port) == KERN_SUCCESS else { return nil }
    }

    deinit { IOServiceClose(port) }

    private func request(_ op: Operation, key: String = "", index: UInt32 = 0,
                         encoding: Encoding? = nil) -> [UInt8]? {
        var message = [UInt8](repeating: 0, count: 80)
        if !key.isEmpty { message[0..<4] = ArraySlice(key.utf8.reversed()) }
        message[42] = op.rawValue
        withUnsafeBytes(of: index.littleEndian) { message.replaceSubrange(44..<48, with: $0) }
        if op == .read {
            message[28] = UInt8(encoding?.size ?? 4)
            if let encoding { message[32..<36] = ArraySlice(encoding.rawValue.utf8.reversed()) }
        }
        var reply = [UInt8](repeating: 0, count: 80)
        var length = reply.count
        let status = IOConnectCallStructMethod(port, 2, message, message.count, &reply, &length)
        guard status == KERN_SUCCESS, length == 80, reply[40] == 0 else { return nil }
        return reply
    }

    func discover() -> [Probe] {
        guard let header = request(.read, key: "#KEY") else { return [] }
        let total = header[48..<52].reduce(UInt32.zero) { ($0 << 8) | UInt32($1) }
        guard (1...16384).contains(total) else { return [] }
        var seen = Set<String>()
        var probes = [Probe]()
        for index in 0..<total {
            guard let item = request(.index, index: index), item[3] == 84 else { continue }
            let key = String(decoding: item[0..<4].reversed(), as: UTF8.self)
            guard Probe.accepts(key), seen.insert(key).inserted,
                  let info = request(.info, key: key),
                  let type = Encoding(rawValue: String(decoding: info[32..<36].reversed(), as: UTF8.self)),
                  info[28] == type.size, info[29...31].allSatisfy({ $0 == 0 }) else { continue }
            probes.append(Probe(key: key, encoding: type))
        }
        return probes.sorted { $0.key < $1.key }
    }

    func read(_ probe: Probe) -> Double? {
        guard let reply = request(.read, key: probe.key, encoding: probe.encoding) else { return nil }
        return probe.encoding.temperature(Array(reply[48..<(48 + probe.encoding.size)]))
    }
}

func identity(_ name: String) -> String {
    var bytes = [CChar](repeating: 0, count: 256)
    var count = bytes.count
    guard sysctlbyname(name, &bytes, &count, nil, 0) == 0, count > 1 else { return "Unavailable" }
    return String(decoding: bytes.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
}

func power() -> String {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
          let source = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() else { return "unknown" }
    switch source as String {
    case "AC Power": return "AC"
    case "Battery Power": return "battery"
    case "UPS Power": return "UPS"
    default: return "unknown"
    }
}

func note(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}

func fail(_ message: String) -> Never {
    note(message)
    exit(1)
}

struct Phase {
    let name: String
    let prompt: String
    let seconds: Int
}

let snapshot = [Phase(name: "Snapshot", prompt: "Keep your Mac as it is.", seconds: 5)]
let comparison = [
    Phase(name: "Idle", prompt: "Leave the Mac idle. Have your activity ready.", seconds: 10),
    Phase(name: "Active", prompt: "Start your chosen activity now.", seconds: 15),
    Phase(name: "Recovery", prompt: "Stop the activity now and leave the Mac idle.", seconds: 15),
]

func median(_ samples: [Double]) -> Double? {
    guard samples.count >= 3 else { return nil }
    let sorted = samples.sorted()
    return (sorted[(sorted.count - 1) / 2] + sorted[sorted.count / 2]) / 2
}

func rows(_ probes: [Probe], _ phases: [[String: [Double]]]) -> [String] {
    probes.compactMap { probe in
        let values = phases.map { median($0[probe.key] ?? []) }
        guard values.contains(where: { $0 != nil }) else { return nil }
        let columns = values.map { value in
            value.map { String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), $0) } ?? "—"
        }
        return "| `\(probe.key)` | \(probe.encoding.rawValue.trimmingCharacters(in: .whitespaces)) | " +
            columns.joined(separator: " | ") + " |"
    }
}

func collect(_ phases: [Phase], save: Bool) {
    let version = ProcessInfo.processInfo.operatingSystemVersion
    let model = identity("hw.model")
    let processor = identity("machdep.cpu.brand_string")
    let os = "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    note("Local read-only report. Nothing is uploaded. Press Control-C to cancel.")
    note("\(model) · \(processor) · macOS \(os)")
    let unsupported = "No readable SMC temperature candidates. You can still report the three values above. Do not use sudo."
    guard let controller = Controller() else { fail(unsupported) }
    let probes = controller.discover()
    guard !probes.isEmpty else { fail(unsupported) }
    var samples = [[String: [Double]]]()
    var sources = Set<String>()
    for phase in phases {
        note("\(phase.name) · \(phase.seconds)s — \(phase.prompt)")
        var readings = [String: [Double]]()
        let start = ProcessInfo.processInfo.systemUptime
        for tick in 0..<phase.seconds {
            sources.insert(power())
            if tick >= phase.seconds - 5 {
                for probe in probes {
                    if let value = controller.read(probe) { readings[probe.key, default: []].append(value) }
                }
            }
            let remaining = start + Double(tick + 1) - ProcessInfo.processInfo.systemUptime
            guard remaining > -1 else { fail("Sampling interrupted. Please retry with the Mac awake.") }
            if remaining > 0 { Thread.sleep(forTimeInterval: remaining) }
        }
        samples.append(readings)
    }
    let data = rows(probes, samples)
    guard !data.isEmpty else { fail(unsupported) }
    let headings = phases.map { "\($0.name) (\($0.seconds)s)" }
    let report = [
        "### FormnilKit sensor report v1",
        "",
        "\(model) · \(processor) · macOS \(os) · Power: \(sources.sorted().joined(separator: ", "))",
        "",
        "SMC candidates only. Median °C over the last 5 seconds of each phase, 1 Hz. Dash = fewer than 3 valid readings.",
        "",
        "| Key | Type | " + headings.joined(separator: " | ") + " |",
        "| --- | --- |" + String(repeating: " ---: |", count: phases.count)
    ] + data
    let markdown = report.joined(separator: "\n") + "\n"
    if save {
        let kind = phases.count == 1 ? "snapshot" : "comparison"
        let filename = "FormnilKit-\(kind).md"
        do {
            try Data(markdown.utf8).write(to: URL(fileURLWithPath: filename), options: .withoutOverwriting)
            note("Saved \(filename) in the current folder.")
        } catch {
            note("Could not create \(filename). Existing files are preserved. Printing the report instead.")
            print(markdown, terminator: "")
            exit(1)
        }
    } else {
        print(markdown, terminator: "")
    }
    note("Done. Review the report before sharing. Describe your activity separately.")
}

#if SELF_TEST
func check(_ condition: Bool) { precondition(condition) }
check(Probe.accepts("Tp0O") && Probe.accepts("Te0C"))
for invalid in ["#KEY", "F0Ac", "T0", "T0000", "T|xx", "Té1"] { check(!Probe.accepts(invalid)) }
check(Encoding.fixed.temperature([32, 128]) == 32.5)
check(Encoding.fixed.temperature([255, 0]) == nil)
check(Encoding.float.temperature([0, 0, 0, 66]) == 32)
check(Encoding.float.temperature([0, 0, 192, 127]) == nil)
check(Encoding.float.temperature([0, 0]) == nil)
check(median([1, 2]) == nil && median([2, 7, 8, 4]) == 5.5)
let fixture = [Probe(key: "Tp00", encoding: .float), Probe(key: "Ta00", encoding: .fixed)]
check(rows(fixture, [["Tp00": [30, 32, 31]], [:], ["Tp00": [29, 31, 30]]]) ==
      ["| `Tp00` | flt | 31.00 | — | 30.00 |"])
print("SensorReport checks passed")
#else
let arguments = CommandLine.arguments.dropFirst()
let options = Set(arguments)
if options == ["--help"] {
    print("""
    swift SensorReport.swift [--compare] [--save]
    Default: 5s snapshot. --compare: 40s guided comparison with your own activity.
    --save creates FormnilKit-snapshot.md or FormnilKit-comparison.md in the current folder.
    Otherwise prints Markdown. No uploads. Never run with sudo.
    """)
} else if arguments.count == options.count && options.isSubset(of: ["--compare", "--save"]) {
    collect(options.contains("--compare") ? comparison : snapshot, save: options.contains("--save"))
} else {
    fail("Use --help for options.")
}
#endif
