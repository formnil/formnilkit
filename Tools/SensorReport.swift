// Standalone contributor tool. Run with swift Tools/SensorReport.swift --help.
import Foundation
import IOKit
import IOKit.ps
import Metal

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

func rows(_ probes: [Probe], _ phases: [[String: [Double]]],
          summary: ResponseSummary? = nil) -> [String] {
    probes.compactMap { probe in
        let values = phases.map { median($0[probe.key] ?? []) }
        guard values.contains(where: { $0 != nil }) else { return nil }
        let columns = values.map { value in
            value.map { String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), ($0 * 100).rounded(.toNearestOrEven) / 100) } ?? "—"
        }
        let result = summary?.responses[probe.key].map { "\($0.rawValue) | " } ?? ""
        return "| `\(probe.key)` | \(probe.encoding.rawValue.trimmingCharacters(in: .whitespaces)) | " +
            result + columns.joined(separator: " | ") + " |"
    }
}

enum Workload { case idle, cpu, gpu }

struct Trial {
    let name: String
    let seconds: Int
    let work: Workload

    static let schedule = [
        Trial(name: "Baseline 1", seconds: 12, work: .idle),
        Trial(name: "CPU 1", seconds: 6, work: .cpu),
        Trial(name: "Baseline 2", seconds: 12, work: .idle),
        Trial(name: "GPU 1", seconds: 6, work: .gpu),
        Trial(name: "Baseline 3", seconds: 12, work: .idle),
        Trial(name: "GPU 2", seconds: 6, work: .gpu),
        Trial(name: "Baseline 4", seconds: 22, work: .idle),
        Trial(name: "CPU 2", seconds: 6, work: .cpu),
        Trial(name: "Recovery", seconds: 10, work: .idle),
    ]
}

// Run short, synchronous slices. No child processes or background work outlive a trial.
func exerciseCPU(workers: Int, until deadline: TimeInterval) {
    DispatchQueue.concurrentPerform(iterations: workers) { worker in
        var x = 0.22 + Double(worker) * 0.001
        while ProcessInfo.processInfo.systemUptime < deadline {
            for _ in 0..<4096 { x = (x - x * x) * 3.91 }
        }
        if !x.isFinite { fail("CPU calculation failed.") }
    }
}

struct MetalWork {
    let queue: MTLCommandQueue
    let pipeline: MTLComputePipelineState
    let output: MTLBuffer
    let deviceType: String

    init?() {
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }
        #if arch(x86_64)
        guard !device.isRemovable else { return nil }
        #endif
        guard let queue = device.makeCommandQueue(),
              let output = device.makeBuffer(length: 262144 * MemoryLayout<Float>.stride),
              let library = try? device.makeLibrary(source: """
              #include <metal_stdlib>
              using namespace metal;
              kernel void iterate(device float *out [[buffer(0)]], uint i [[thread_position_in_grid]]) {
                  float4 x = float4(0.11f, 0.21f, 0.31f, 0.41f) + float(i % 31) * 0.001f;
                  for (uint j = 0; j < 4096; ++j) x = (x - x * x) * 3.91f;
                  out[i] = dot(x, x);
              }
              """, options: nil),
              let kernel = library.makeFunction(name: "iterate"),
              let pipeline = try? device.makeComputePipelineState(function: kernel),
              pipeline.maxTotalThreadsPerThreadgroup >= 128 else { return nil }
        self.queue = queue
        self.output = output
        self.pipeline = pipeline
        deviceType = device.hasUnifiedMemory ? "unified memory" : "discrete memory"
    }

    func run(until deadline: TimeInterval) -> Int {
        var completed = 0
        while ProcessInfo.processInfo.systemUptime < deadline {
            autoreleasepool {
                guard let command = queue.makeCommandBuffer(),
                      let encoder = command.makeComputeCommandEncoder() else { fail("Metal encoder unavailable.") }
                encoder.setComputePipelineState(pipeline)
                encoder.setBuffer(output, offset: 0, index: 0)
                encoder.dispatchThreadgroups(MTLSize(width: 2048, height: 1, depth: 1),
                                             threadsPerThreadgroup: MTLSize(width: 128, height: 1, depth: 1))
                encoder.endEncoding()
                command.commit()
                command.waitUntilCompleted()
                guard command.status == .completed else { fail("Metal calculation failed.") }
                completed += 1
            }
        }
        return completed
    }
}

func stopReason(maximum: Double?, nominal: Bool, stablePower: Bool) -> String? {
    guard nominal else { return "macOS thermal pressure is elevated." }
    guard stablePower else { return "Power source changed." }
    guard let maximum else { return "No readable candidates." }
    guard maximum < 90 else { return "A candidate reached the 90 °C test cutoff." }
    return nil
}

/// Compare each load with its own immediately preceding baseline.
/// Round before scoring so a reader can reproduce the result from the Markdown table.
struct ResponseSummary {
    enum Response: String {
        case cpu = "CPU-responsive"
        case gpu = "GPU-responsive"
        case inconclusive = "Inconclusive"
        case incomplete = "Incomplete"
    }
    private(set) var responses = [String: Response]()
    var cpu = [String]()
    var gpu = [String]()
    var inconclusive = 0
    var incomplete = 0

    static func classify(_ medians: [Double?]) -> Response {
        guard medians.count == Trial.schedule.count else { return .incomplete }
        let values = medians.compactMap { $0 }
        guard values.count == medians.count else { return .incomplete }
        let hundredths = values.map { Int(($0 * 100).rounded(.toNearestOrEven)) }
        let rises = stride(from: 1, to: 8, by: 2).map { hundredths[$0] - hundredths[$0 - 1] }
        let cpu = [rises[0], rises[3]]
        let gpu = [rises[1], rises[2]]
        func separates(_ target: [Int], _ other: [Int]) -> Bool {
            guard let weakest = target.min(), let strongest = other.max() else { return false }
            return weakest >= 600 && weakest - strongest >= 400
        }
        if separates(cpu, gpu) { return .cpu }
        if separates(gpu, cpu) { return .gpu }
        return .inconclusive
    }

    init(_ probes: [Probe], _ phases: [[String: [Double]]]) {
        for probe in probes {
            let medians = phases.map { median($0[probe.key] ?? []) }
            guard medians.contains(where: { $0 != nil }) else { continue }
            let response = Self.classify(medians)
            responses[probe.key] = response
            switch response {
            case .cpu: cpu.append(probe.key)
            case .gpu: gpu.append(probe.key)
            case .inconclusive: inconclusive += 1
            case .incomplete: incomplete += 1
            }
        }
    }

    var terminal: String {
        func list(_ keys: [String]) -> String {
            keys.isEmpty ? "none" : keys.joined(separator: " ")
        }
        return """
        Workload responses · \(responses.count) keys
        CPU-responsive (\(cpu.count)): \(list(cpu))
        GPU-responsive (\(gpu.count)): \(list(gpu))
        Inconclusive: \(inconclusive) · Incomplete: \(incomplete)
        Workload responses alone cannot identify a sensor’s physical location.
        """
    }

    var markdown: [String] {
        func list(_ keys: [String]) -> String {
            keys.isEmpty ? "none" : keys.map { "`\($0)`" }.joined(separator: " ")
        }
        return [
            "#### Workload responses",
            "",
            "- CPU-responsive (\(cpu.count)): \(list(cpu))",
            "- GPU-responsive (\(gpu.count)): \(list(gpu))",
            "- Inconclusive: \(inconclusive)",
            "- Incomplete: \(incomplete)",
            "",
            "Both rises must reach 6 °C above their own baselines and exceed the largest rise under the other workload by at least 4 °C. All nine phase medians are required.",
            "These are candidates for review. Shared heating and unrelated activity can affect the result.",
            ""
        ]
    }
}

func automatedReport(_ controller: Controller, _ probes: [Probe], identity: String) -> [String] {
    let system = ProcessInfo.processInfo
    let workers = max(1, min(3, system.activeProcessorCount - 1))
    let source = power()
    var peak = 0.0
    func sample() -> [String: Double] {
        var values = [String: Double]()
        for probe in probes { values[probe.key] = controller.read(probe) }
        let maximum = values.values.max()
        if let reason = stopReason(maximum: maximum, nominal: system.thermalState == .nominal,
                                   stablePower: power() == source) {
            fail("Automatic test stopped. \(reason) You can still run a snapshot without --auto.")
        }
        peak = max(peak, maximum ?? 0)
        return values
    }

    note("Automatic CPU and Metal trials · about 92s. Leave the Mac idle. Control-C cancels.")
    _ = sample()
    guard let gpu = MetalWork() else {
        fail("A built-in Metal device and shader compiler are required. Try a snapshot without --auto.")
    }

    var samples = [[String: [Double]]]()
    var batches = [Int]()
    for (index, trial) in Trial.schedule.enumerated() {
        note("[\(index + 1)/\(Trial.schedule.count)] \(trial.name) · \(trial.seconds)s")
        var readings = [String: [Double]]()
        var completed = 0
        let start = system.systemUptime
        let clock = Date()
        for step in 1...(trial.seconds * 2) {
            let deadline = start + Double(step) / 2
            switch trial.work {
            case .idle: Thread.sleep(forTimeInterval: max(0, deadline - system.systemUptime))
            case .gpu:
                completed += gpu.run(until: deadline)
            case .cpu:
                // Limit shared package heating so the GPU comparison remains informative.
                for pulse in 0..<5 {
                    let end = deadline - Double(4 - pulse) / 10
                    let pause = end - 0.075 - system.systemUptime
                    if pause > 0 { Thread.sleep(forTimeInterval: pause) }
                    exerciseCPU(workers: workers, until: end)
                }
            }
            let values = sample()
            guard system.systemUptime - deadline < 0.4,
                  abs(Date().timeIntervalSince(clock) - (system.systemUptime - start)) < 1 else {
                fail("Sampling interrupted. Retry with the Mac awake.")
            }
            if step > trial.seconds * 2 - 6 {
                for (key, value) in values { readings[key, default: []].append(value) }
            }
        }
        if trial.work == .gpu {
            guard completed > 0 else { fail("No Metal work completed.") }
            batches.append(completed)
        }
        samples.append(readings)
    }
    let summary = ResponseSummary(probes, samples)
    let data = rows(probes, samples, summary: summary)
    guard !data.isEmpty else { fail("No stable temperature readings. Try a snapshot instead.") }
    note(summary.terminal)
    let headings = Trial.schedule.map { "\($0.name) (\($0.seconds)s)" }
    return [
        "### FormnilKit automatic sensor report v2",
        "",
        "\(identity) · Power: \(source) · CPU workers: \(workers) · Metal: \(gpu.deviceType)",
        "",
        "CPU target: 75 ms of work per 100 ms. GPU target: continuous Metal compute. Completed Metal batches: \(batches.map(String.init).joined(separator: ", ")). Highest candidate: \(peak.formatted(.number.precision(.fractionLength(1)))) °C.",
        "",
        "SMC candidates only. Median °C of the final six samples per phase at 2 Hz. Dash = fewer than three valid samples.",
        "",
    ] + summary.markdown + [
        "| Key | Type | Response | " + headings.joined(separator: " | ") + " |",
        "| --- | --- | --- |" + String(repeating: " ---: |", count: headings.count)
    ] + data
}

func collect(_ phases: [Phase], automatic: Bool, save: Bool) {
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
    if automatic {
        let report = automatedReport(controller, probes, identity: "\(model) · \(processor) · macOS \(os)")
        output(report, kind: "automatic", save: save)
        return
    }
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
    output(report, kind: phases.count == 1 ? "snapshot" : "comparison", save: save)
}

func output(_ report: [String], kind: String, save: Bool) {
    let markdown = report.joined(separator: "\n") + "\n"
    if save {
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
    note("Done. Review the report before sharing.")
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
check(Trial.schedule.map(\.work) == [.idle, .cpu, .idle, .gpu, .idle, .gpu, .idle, .cpu, .idle])
check(Trial.schedule.reduce(0) { $0 + $1.seconds } == 92)
check(stopReason(maximum: 89.9, nominal: true, stablePower: true) == nil)
check(stopReason(maximum: 90, nominal: true, stablePower: true) != nil)
check(stopReason(maximum: nil, nominal: true, stablePower: true) != nil)
check(stopReason(maximum: 35, nominal: false, stablePower: true) != nil)
check(stopReason(maximum: 35, nominal: true, stablePower: false) != nil)
let boundaries: [Double?] = [30, 36, 31, 33, 32, 33, 34, 40, 30]
check(ResponseSummary.classify(boundaries) == .cpu)
check(ResponseSummary.classify([30, 31, 32, 40, 33, 43, 34, 35, 37]) == .gpu)
check(ResponseSummary.classify([30, 35.99, 31, 33, 32, 33, 34, 40, 30]) == .inconclusive)
check(ResponseSummary.classify([30, 36, 31, 33.01, 32, 33, 34, 40, 30]) == .inconclusive)
check(ResponseSummary.classify([30, 38, nil, 33, 32, 33, 34, 40, 30]) == .incomplete)
check(ResponseSummary.classify([]) == .incomplete)
let simulated = boundaries.map { value in
    ["Tp00": Array(repeating: value!, count: 6), "Ta00": [34.0, 34.0, 34.0]]
}
let summary = ResponseSummary(fixture, simulated)
check(summary.cpu == ["Tp00"] && summary.gpu.isEmpty && summary.inconclusive == 1)
check(summary.terminal.contains("CPU-responsive (1): Tp00"))
check(rows(fixture, simulated, summary: summary)[0].contains("| CPU-responsive |"))
print("SensorReport checks passed")
#else
let arguments = CommandLine.arguments.dropFirst()
let options = Set(arguments)
if options == ["--help"] {
    print("""
    swift SensorReport.swift [--auto | --compare] [--save]
    Default: 5s snapshot. --compare: 40s guided comparison with your own activity.
    --auto runs two CPU and two GPU trials in about 92s and summarizes responses.
    --save creates FormnilKit-automatic.md, FormnilKit-snapshot.md or FormnilKit-comparison.md.
    Otherwise prints Markdown. No uploads. Never run with sudo.
    """)
} else if arguments.count == options.count && options.isSubset(of: ["--compare", "--auto", "--save"]),
          !options.isSuperset(of: ["--compare", "--auto"]) {
    collect(options.contains("--compare") ? comparison : snapshot, automatic: options.contains("--auto"), save: options.contains("--save"))
} else {
    fail("Use --help for options.")
}
#endif
