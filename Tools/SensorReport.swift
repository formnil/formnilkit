// Standalone contributor tool. Run with swift Tools/SensorReport.swift --help.
import Foundation
import IOKit
import IOKit.ps
import Metal

// BEGIN FORMNIL TERMINAL 1
// Original FORMNIL terminal wordmark and renderer. Copy this block intact.
import AppKit
import Darwin

struct FormnilTerminal: Sendable {
    // Open hinged L in terminal cells. Only the Interval takes the accent color.
    private static let rows = [
        ("██▀▀▀▀", "  ▟███▛", " ██▀▀▀█▙ ██▙ ▟██ ▐▙   ▌ ▌ ▌"),
        ("██▀▀  ", "█▛   ▟█", " ██▄▄▄█▛ ██ ▀ ██ ▐ ▜▙ ▌ ▌ ▌"),
        ("██    ", "▟███▛  ", " ██  ▜█▙ ██   ██ ▐   ▜▌ ▌ ▙▄▄▄▄▄")
    ]
    static let markWidth = rows.map { $0.0.count + $0.1.count + $0.2.count }.max()!

    let styled: Bool
    let colored: Bool
    let live: Bool
    let columns: Int

    static func current(plain: Bool) -> Self {
        let env = ProcessInfo.processInfo.environment
        let tty = isatty(STDOUT_FILENO) == 1 && isatty(STDERR_FILENO) == 1
        let enabled = tty && !plain && env["TERM"] != "dumb" && env["CI"] == nil
        let readable = enabled && !NSWorkspace.shared.isVoiceOverEnabled
        let width = terminalWidth()
        return Self(styled: readable, colored: readable && env["NO_COLOR"] == nil,
                    live: readable && width >= 24 && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
                    columns: width)
    }

    static func terminalWidth() -> Int {
        var size = winsize()
        guard ioctl(STDERR_FILENO, TIOCGWINSZ, &size) == 0 else { return 0 }
        return Int(size.ws_col)
    }

    private func accent(_ text: String) -> String {
        guard colored, !text.isEmpty else { return text }
        let env = ProcessInfo.processInfo.environment
        let rgb = ["truecolor", "24bit"].contains(env["COLORTERM"] ?? "")
        let palette = (env["TERM"] ?? "").contains("256color") ? "38;5;166" : "31"
        let code = rgb ? "38;2;230;75;32" : palette
        return "\u{1B}[" + code + "m" + text + "\u{1B}[0m"
    }

    func bold(_ text: String) -> String {
        colored ? "\u{1B}[1m" + text + "\u{1B}[0m" : text
    }

    // Callers supply short, single-cell labels. Leave the final column free.
    func pair(_ left: String, _ right: String) -> String {
        let space = min(columns - 1, 60) - left.count - right.count
        return left + (space >= 2 ? String(repeating: " ", count: space) : "\n") + right
    }

    func header(symbol: String, product: String, tool: String, detail: String) -> String {
        guard styled else { return "" }
        let word = columns > Self.markWidth
            ? Self.rows.map { $0.0 + accent($0.1) + $0.2 }.joined(separator: "\n")
            : "FORMNIL"
        let name = "\(symbol)  \(product) / \(tool)"
        let compact = "\(symbol)  \(tool)"
        let space = min(60, columns - 1) - detail.count - 2
        let title = name.count <= space ? name : (compact.count <= space ? compact : tool)
        return word + "\n\n" + bold(pair(title, detail)) + "\n"
    }

    func progress(_ title: String, elapsed: Int, total: Int, width: Int) -> String {
        let duration = max(1, total)
        let done = max(0, min(duration, elapsed))
        let percent = String(format: "%3d%%", done * 100 / duration)
        let seconds = duration - done
        let clock = String(format: "%02d:%02d   %02d:%02d", done / 60, done % 60, seconds / 60, seconds % 60)
        let limit = min(60, width - 1)
        let tail = limit >= 52 ? "  " + percent + "  " + clock + " left" : "  " + percent
        let label = title.padding(toLength: 13, withPad: " ", startingAt: 0)
        let length = limit - label.count - tail.count
        guard length >= 6 else {
            return String(title.prefix(max(0, limit - 5))) + " " + percent
        }
        let fill = length * done / duration
        return label + accent(String(repeating: "━", count: fill)) +
            String(repeating: "─", count: length - fill) + tail
    }

    func write(_ message: String) {
        FileHandle.standardError.write(Data(message.utf8))
    }

    // Only replace the current line. Never hide the cursor or take over the screen.
    func tick(_ title: String, elapsed: Int, total: Int) {
        guard live else { return }
        let width = Self.terminalWidth()
        guard width >= 12 else { return }
        write("\r\u{1B}[2K" + progress(title, elapsed: elapsed, total: total, width: width))
    }

    func clearProgress() {
        if live { write("\r\u{1B}[2K") }
    }

    func status(_ label: String, _ message: String) -> String {
        guard styled else { return label + "  " + message }
        let prefix = label == "Error" || label == "Warning" ? accent(label) : bold(label)
        let joiner = label.count + message.count + 2 < columns ? "  " : "\n"
        return prefix + joiner + message
    }
}
// END FORMNIL TERMINAL 1

// The picker only builds arguments. Direct commands and menu choices share the same runner.
struct ReportMenu {
    enum Mode: Int, CaseIterable {
        case snapshot = 1, automatic, power, comparison, replay

        var item: (title: String, duration: String, hint: String, flag: String) {
            switch self {
            case .snapshot: ("Quick snapshot", "5 sec", "Read temperatures without starting a workload.", "--snapshot")
            case .automatic: ("CPU & GPU", "1 min 32 sec", "Run two CPU and two GPU trials. Keep power steady.", "--auto")
            case .power: ("Power rails", "2 min 04 sec", "Experimental CPU, GPU and memory tests. Stay on one source.", "--power")
            case .comparison: ("Guided comparison", "40 sec", "Start your own activity when prompted.", "--compare")
            case .replay: ("Replay a recording", "Offline", "Analyze a local JSON file without using the sensors.", "--replay")
            }
        }
    }

    var mode = Mode.snapshot
    var save = true
    var record = false
    var output: String { save ? "Save Markdown" : "Print in Terminal" }

    mutating func move(_ delta: Int) {
        let count = Mode.allCases.count
        select(Mode.allCases[(mode.rawValue - 1 + delta + count) % count])
    }

    mutating func select(_ newMode: Mode) {
        if newMode != mode { record = false }
        mode = newMode
    }

    func arguments(file: String? = nil) -> [String] {
        var args = [mode.item.flag]
        if mode == .replay, let file { args.append(file) }
        if mode == .automatic && record { args.append("--record") }
        if save { args.append("--save") }
        return args
    }

    func lines(_ screen: FormnilTerminal) -> [String] {
        var result = Mode.allCases.map { entry in
            let marker = entry == mode ? "›" : " "
            let line = screen.pair(" \(marker)  \(entry.rawValue)   " + entry.item.title, entry.item.duration + " ")
            return entry == mode && screen.colored ? "\u{1B}[7m" + line + "\u{1B}[0m" : line
        }
        result += ["", mode.item.hint, "", screen.pair("← →  Output", output)]
        if mode == .automatic {
            result.append(screen.pair("R    Record JSON", record ? "On · omit Mac identity" : "Off"))
        } else {
            result.append("Nothing is uploaded.")
        }
        result += ["", "↑ ↓  Select     1–5  Jump     Return  Start     Q  Quit"]
        return result
    }

    // Restore canonical input before a file prompt, workload or exit.
    mutating func navigate(_ screen: FormnilTerminal) -> Bool? {
        var original = termios()
        guard tcgetattr(STDIN_FILENO, &original) == 0 else { return nil }
        var input = original
        input.c_lflag &= ~tcflag_t(ICANON | ECHO | ISIG | IEXTEN)
        withUnsafeMutableBytes(of: &input.c_cc) {
            $0[Int(VMIN)] = 1
            $0[Int(VTIME)] = 0
        }
        guard tcsetattr(STDIN_FILENO, TCSANOW, &input) == 0 else { return nil }
        defer { tcsetattr(STDIN_FILENO, TCSANOW, &original) }
        func byte() -> UInt8? {
            var value: UInt8 = 0
            return read(STDIN_FILENO, &value, 1) == 1 ? value : nil
        }
        func nextByte() -> UInt8? {
            var fd = pollfd(fd: STDIN_FILENO, events: Int16(POLLIN), revents: 0)
            return poll(&fd, 1, 120) > 0 ? byte() : nil
        }
        let count = lines(screen).count
        func clear() {
            screen.write("\r\u{1B}[\(count - 1)A\u{1B}[J")
        }
        while true {
            screen.write(lines(screen).joined(separator: "\n"))
            guard let key = byte() else { clear(); return false }
            if FormnilTerminal.terminalWidth() < 61 {
                note("")
                return nil
            }
            clear()
            switch key {
            case 3, 4, 81, 113: return false
            case 10, 13: return true
            case 49...53:
                if let choice = Mode(rawValue: Int(key - 48)) { select(choice) }
            case 82, 114:
                if mode == .automatic { record.toggle() }
            case 27:
                guard let prefix = nextByte() else { return false }
                guard prefix == 91 || prefix == 79, let direction = nextByte() else { continue }
                switch direction {
                case 65: move(-1)
                case 66: move(1)
                case 67, 68: save.toggle()
                default: break
                }
            default: break
            }
        }
    }

    static func ask(_ prompt: String, choices: [String]) -> String? {
        while true {
            Display.screen.write(prompt + " ")
            guard let line = readLine() else { return nil }
            let answer = line.trimmingCharacters(in: .whitespaces).lowercased()
            if answer == "q" { return nil }
            if choices.contains(answer) { return answer }
            note("Choose a listed option or Q to quit.")
        }
    }

    mutating func numbered() -> Bool {
        for entry in Mode.allCases {
            note("\(entry.rawValue)  \(entry.item.title) · \(entry.item.duration)")
        }
        guard let answer = Self.ask("Choose 1–5 or Q to quit", choices: ["1", "2", "3", "4", "5"]),
              let number = Int(answer), let entry = Mode(rawValue: number) else { return false }
        select(entry)
        note(entry.item.hint)
        if mode == .automatic {
            guard let choice = Self.ask("Also record JSON without Mac identity? [y/N]", choices: ["", "n", "y"]) else { return false }
            record = choice == "y"
        }
        guard let target = Self.ask("Save Markdown or print in Terminal? [S/p]", choices: ["", "s", "p"]) else { return false }
        save = target != "p"
        return true
    }

    static func choose() -> [String] {
        let screen = Display.screen
        if screen.styled { Display.start("Choose a test") } else { note("SensorReport · Choose a test") }
        var menu = ReportMenu()
        var size = winsize()
        let fits = ioctl(STDERR_FILENO, TIOCGWINSZ, &size) == 0 && size.ws_row >= 19 && screen.columns >= 61
        let chosen = screen.live && fits ? menu.navigate(screen) : nil
        if let chosen {
            guard chosen else { exit(0) }
        } else {
            guard menu.numbered() else { exit(0) }
        }
        if chosen != nil {
            screen.write("\u{1B}[2A\u{1B}[J")
            note(screen.bold(screen.pair("<>  FormnilKit / SensorReport", menu.mode.item.title)) + "\n")
        } else {
            note(screen.bold(menu.mode.item.title) + "\n")
        }
        note(screen.pair("Output", menu.output))
        if menu.mode == .replay {
            screen.write("Recording path [FormnilKit-recording.json] ")
            guard let line = readLine() else { exit(0) }
            let path = line.trimmingCharacters(in: .whitespaces)
            let file = path.isEmpty ? Recording.filename : (path as NSString).expandingTildeInPath
            return menu.arguments(file: file)
        }
        return menu.arguments()
    }
}

enum Display {
    static let screen = FormnilTerminal.current(plain: CommandLine.arguments.contains("--plain"))

    static func start(_ mode: String) {
        guard screen.styled else { return }
        note(screen.header(symbol: "<>", product: "FormnilKit", tool: "SensorReport", detail: mode))
    }

    static func results(_ summary: ResponseSummary, save: Bool) {
        guard screen.styled, save else {
            note(summary.terminal)
            return
        }
        note(screen.bold(screen.pair("Workload responses", "\(summary.responses.count) keys")))
        let counts = [
            ("CPU-responsive", summary.cpu.count), ("GPU-responsive", summary.gpu.count),
            ("Secondary", summary.secondary.count), ("Possible aliases", summary.shared.count),
            ("Inconclusive", summary.inconclusive), ("Incomplete", summary.incomplete)
        ]
        for (label, value) in counts { note(screen.pair(label, String(value))) }
        let caution = screen.columns >= 48 ? "Responses alone cannot confirm sensor locations." : "Locations unconfirmed."
        note("\n" + caution + "\n")
    }

    static func saved(_ filename: String) {
        note(screen.styled ? screen.status("Saved", filename) : "Saved \(filename) in the current folder.")
    }
}

enum Encoding: String, Codable {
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

struct Probe: Codable, Equatable {
    let key: String
    let encoding: Encoding

    static func accepts(_ key: String) -> Bool {
        key.utf8.count == 4 && key.first == "T" && key.utf8.allSatisfy {
            (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0)
        }
    }
}

/// Read only the index, key metadata and temperature candidates and opt-in research keys.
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

    func railKeys() -> [String] {
        RailStudy.keys.filter { key in
            guard let info = request(.info, key: key), info[28] == 4,
                  info[29...31].allSatisfy({ $0 == 0 }) else { return false }
            return String(decoding: info[32..<36].reversed(), as: UTF8.self) == Encoding.float.rawValue
        }
    }

    func rail(_ key: String) -> Double? {
        guard RailStudy.keys.contains(key), let row = request(.read, key: key, encoding: .float) else { return nil }
        return RailStudy.decode(Array(row[48..<52]))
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
    let screen = Display.screen
    screen.clearProgress()
    note(screen.styled ? screen.status("Error", message) : message)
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

enum Workload { case idle, cpu, gpu, copy }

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
/// Screen using the unrounded local traces. Only aggregate results leave memory.
struct ResponseSummary {
    enum Response: String {
        case cpu = "CPU-responsive"
        case gpu = "GPU-responsive"
        case isolated = "Secondary response"
        case shared = "Possible alias"
        case inconclusive = "Inconclusive"
        case incomplete = "Incomplete"
    }
    private(set) var responses = [String: Response]()
    var cpu = [String]()
    var gpu = [String]()
    var secondary = [String]()
    var shared = [String]()
    var inconclusive = 0
    var incomplete = 0

    // A common rise across both workloads is weak evidence even when it is large.
    struct Contrast {
        let response: Response
        let strength: Double

        init(_ medians: [Double?]) {
            let values = medians.compactMap { $0 }
            guard medians.count == Trial.schedule.count, values.count == medians.count else {
                response = .incomplete
                strength = 0
                return
            }
            let rises = stride(from: 1, to: 8, by: 2).map { values[$0] - values[$0 - 1] }
            let cpu = [rises[0], rises[3]]
            let gpu = [rises[1], rises[2]]
            func separates(_ target: [Double], _ other: [Double]) -> Bool {
                guard let weakest = target.min(), let strongest = other.max() else { return false }
                return weakest >= 6 && weakest - strongest >= 2 && weakest >= 1.4 * strongest
            }
            if separates(cpu, gpu) { response = .cpu }
            else if separates(gpu, cpu) { response = .gpu }
            else { response = .inconclusive }
            strength = (response == .cpu ? cpu : gpu).reduce(0, +) / 2
        }
    }

    // Look for a similarly responding channel with a distinct trace. A channel
    // that mirrors other keys can be an aggregate even if its source changes.
    static func screen(_ phases: [[Double?]], traces: [[Double?]]) -> [Response] {
        precondition(phases.count == traces.count)
        let contrasts = phases.map(Contrast.init)
        var identical = [Int](repeating: 0, count: traces.count)
        let ticks = traces.first?.count ?? 0
        for tick in 0..<ticks {
            var counts = [Double: Int]()
            for trace in traces {
                if let value = trace[tick] { counts[value, default: 0] += 1 }
            }
            for index in traces.indices {
                if let value = traces[index][tick], counts[value, default: 0] > 1 {
                    identical[index] += 1
                }
            }
        }
        var decisions = contrasts.map(\.response)
        for target in [Response.cpu, .gpu] {
            let candidates = contrasts.indices.filter { contrasts[$0].response == target }
            var distinct = [Int]()
            for i in candidates {
                let valid = traces[i].compactMap { $0 }.count
                if ticks < 24 || valid * 10 < ticks * 9 { decisions[i] = .incomplete }
                else if identical[i] * 10 >= valid * 9 { decisions[i] = .shared }
                else { distinct.append(i) }
            }
            guard let peak = distinct.map({ contrasts[$0].strength }).max() else { continue }
            let strong = distinct.filter { contrasts[$0].strength >= 0.70 * peak }
            for i in distinct {
                let hasPeer = strong.contains(i) && strong.contains { j in
                    guard i != j else { return false }
                    var distance = 0.0
                    var pairs = 0
                    for (a, b) in zip(traces[i], traces[j]) {
                        guard let a, let b else { continue }
                        pairs += 1
                        distance += abs(a - b)
                    }
                    return pairs * 10 >= ticks * 8 && distance <= 0.8 * Double(pairs)
                }
                if !hasPeer { decisions[i] = .isolated }
            }
        }
        return decisions
    }

    init(_ probes: [Probe], _ phases: [[String: [Double]]], frames: [[String: Double]]) {
        let medians = probes.map { probe in phases.map { median($0[probe.key] ?? []) } }
        let traces = probes.map { probe in frames.map { $0[probe.key] } }
        let decisions = Self.screen(medians, traces: traces)
        for (i, probe) in probes.enumerated() {
            guard medians[i].contains(where: { $0 != nil }) else { continue }
            let response = decisions[i]
            responses[probe.key] = response
            switch response {
            case .cpu: cpu.append(probe.key)
            case .gpu: gpu.append(probe.key)
            case .isolated: secondary.append(probe.key)
            case .shared: shared.append(probe.key)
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
        Secondary responses: \(secondary.count) · Possible aliases: \(shared.count)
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
            "- Secondary responses (\(secondary.count)): \(list(secondary))",
            "- Possible aliases (\(shared.count)): \(list(shared))",
            "- Inconclusive: \(inconclusive)",
            "- Incomplete: \(incomplete)",
            "",
            "Both rises must reach 6 °C and beat the other workload by at least 2 °C and 40%. Primary responses also require strength and a distinct peer trace. See the contribution guide for the screening rules.",
            "These are candidates for review. Shared heating and unrelated activity can affect the result.",
            ""
        ]
    }
}

/// An allowlist of non-identifying fields. No free-form labels, host identifiers,
/// absolute times, file paths, saved scores or hardware objects are serialized.
struct Recording: Codable, Equatable {
    static let filename = "FormnilKit-recording.json"
    static let anonymous = "Hardware identity omitted"
    static let limit = 8 * 1024 * 1024

    let version: Int
    let sampleHz: Int
    let phaseSeconds: [Int]
    let probes: [Probe]
    let source: String
    let workers: Int
    let memory: String
    let batches: [Int]
    let samples: [[Double?]]

    init(probes: [Probe], source: String, workers: Int, memory: String,
         batches: [Int], frames: [[String: Double]]) {
        version = 1
        sampleHz = 2
        phaseSeconds = Trial.schedule.map { $0.seconds }
        self.probes = probes
        self.source = source
        self.workers = workers
        self.memory = memory
        self.batches = batches
        samples = frames.map { frame in probes.map { frame[$0.key] } }
    }

    enum Problem: Error { case invalidRecording }

    func validate() throws {
        guard version == 1, sampleHz == 2, phaseSeconds == Trial.schedule.map({ $0.seconds }),
              (1...1024).contains(probes.count), probes.allSatisfy({ Probe.accepts($0.key) }),
              Set(probes.map { $0.key }).count == probes.count,
              ["AC", "battery", "UPS", "unknown"].contains(source),
              ["unified memory", "discrete memory"].contains(memory),
              (1...3).contains(workers), batches.count == 2, batches.allSatisfy({ $0 > 0 }),
              samples.count == phaseSeconds.reduce(0, +) * sampleHz else { throw Problem.invalidRecording }
        for frame in samples {
            guard frame.count == probes.count, frame.contains(where: { $0 != nil }) else {
                throw Problem.invalidRecording
            }
            for case let value? in frame {
                guard value.isFinite, value >= 1, value < 90 else { throw Problem.invalidRecording }
            }
        }
    }

    static func decode(_ data: Data) throws -> Recording {
        guard data.count <= limit else { throw Problem.invalidRecording }
        let recording = try JSONDecoder().decode(Recording.self, from: data)
        try recording.validate()
        return recording
    }

    func export() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(self)
        guard try Self.decode(data) == self else { throw Problem.invalidRecording }
        try data.write(to: URL(fileURLWithPath: Self.filename), options: .withoutOverwriting)
    }

    // Each row contains all probes at one nominal half-second tick. Preserve missing
    // samples in their original columns so peers are compared at the same instant.
    func measurements() -> (frames: [[String: Double]], phases: [[String: [Double]]]) {
        var frames = [[String: Double]]()
        var phases = [[String: [Double]]]()
        for seconds in phaseSeconds {
            var tail = [String: [Double]]()
            let count = seconds * sampleHz
            for tick in 0..<count {
                var frame = [String: Double]()
                for (probe, value) in zip(probes, samples[frames.count]) {
                    guard let value else { continue }
                    frame[probe.key] = value
                    if tick >= count - 6 { tail[probe.key, default: []].append(value) }
                }
                frames.append(frame)
            }
            phases.append(tail)
        }
        return (frames, phases)
    }
}

func replay(_ file: String, save: Bool) {
    let url = URL(fileURLWithPath: file)
    do {
        let info = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard info.isRegularFile == true, let size = info.fileSize, size <= Recording.limit else {
            throw Recording.Problem.invalidRecording
        }
        let recording = try Recording.decode(Data(contentsOf: url))
        note(Display.screen.styled ? "Offline replay. No hardware test.\n" : "Offline replay. No sensor access or workload.")
        output(render(recording, identity: Recording.anonymous, save: save), kind: "replay", save: save)
    } catch {
        fail("Cannot replay this file. Use a complete version 1 SensorReport JSON recording (up to 8 MiB).")
    }
}

// Research only. These keys and candidate units are not catalog mappings.
enum RailStudy {
    static let watts = ["PSTR", "PMVR", "PMVC", "PPBR", "PP0b", "PP1b", "PO5R", "PBLR"]
    static let currents = ["IMVR", "IMVC", "IPBR"]
    static let keys = watts + currents + ["VP0R"]
    static let schedule = Trial.schedule + [
        Trial(name: "Copy 1", seconds: 6, work: .copy),
        Trial(name: "Rest", seconds: 10, work: .idle),
        Trial(name: "Copy 2", seconds: 6, work: .copy),
        Trial(name: "Final", seconds: 10, work: .idle)
    ]

    static func chargingState() -> String {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return "unknown" }
        for item in sources {
            guard let data = IOPSGetPowerSourceDescription(info, item)?.takeUnretainedValue() as? [String: Any],
                  data[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let charging = data[kIOPSIsChargingKey] as? Bool else { continue }
            return charging ? "charging" : "not charging"
        }
        return "unknown"
    }

    static func decode(_ bytes: [UInt8]) -> Double? {
        guard bytes.count == 4 else { return nil }
        let bits = bytes.reversed().reduce(UInt32.zero) { ($0 << 8) | UInt32($1) }
        let value = Double(Float(bitPattern: bits))
        return value.isFinite && abs(value) <= 1000 ? value : nil
    }

    // Subtract within each poll. Missing operands never become zero.
    static func derived(_ row: [String: Double]) -> [String: Double] {
        var result = [String: Double]()
        if let a = row["PMVR"], let b = row["PMVC"] { result["PMVR − PMVC"] = a - b }
        if let b = row["PMVC"], let i = row["IMVC"] { result["|PMVC − 3.8 × IMVC|"] = abs(b - 3.8 * i) }
        if let v = row["VP0R"] {
            for (p, i) in [("PMVR", "IMVR"), ("PPBR", "IPBR")] {
                if let w = row[p], let amps = row[i] {
                    result["|\(p) − VP0R × \(i)|"] = abs(w - v * amps)
                }
            }
        }
        return result
    }

    static func contrasts(_ levels: [Double?], work: Workload) -> [Double?] {
        guard levels.count == schedule.count else { return [] }
        return schedule.indices.filter { schedule[$0].work == work }.map { i in
            guard i > 0, let baseline = levels[i-1], let active = levels[i] else { return nil }
            return active - baseline
        }
    }

    // A descriptive screen only. A shared supply can pass for several workloads.
    static func repeatedRise(_ levels: [Double?], work: Workload) -> Bool {
        guard levels.count == schedule.count, work != .idle else { return false }
        let idle = schedule.indices.filter { schedule[$0].work == .idle }
        let active = schedule.indices.filter { schedule[$0].work == work }
        guard (idle + active).allSatisfy({ levels[$0] != nil }),
              let highest = idle.compactMap({ levels[$0] }).max(),
              let lowest = active.compactMap({ levels[$0] }).min() else { return false }
        return lowest >= highest + 0.1
    }

    static func number(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    static func render(_ frames: [[String: Double]], host: String, source: String,
                       workers: Int, memory: String, batches: [Int]) -> [String] {
        let samples = frames.map { $0.merging(derived($0)) { original, _ in original } }
        let checks = Set(frames.flatMap { derived($0).keys }).sorted()
        let loads: [(Workload, String)] = [(.cpu, "CPU"), (.gpu, "GPU"), (.copy, "Copy")]
        var rises = Array(repeating: [String](), count: loads.count)
        var report = [
            "### FormnilKit power research v1", "",
            "\(host) · Power: \(source) · CPU workers: \(workers) · Metal: \(memory)",
            "Metal batches: " + batches.map(String.init).joined(separator: ", ") + ". Copy: two 32 MiB buffers. Target: 30 ms per 100 ms for each load.",
            "", "**Unverified.** Candidate units only. Shared rails can overlap. Differences do not establish conversion losses.",
        ]
        var changes = [
            "", "Each pair shows changes from the preceding idle median, in trial order. A dash means insufficient samples.",
            "", "| Key | Unit | CPU 1 / 2 | GPU 1 / 2 | Copy 1 / 2 |",
            "| --- | --- | ---: | ---: | ---: |"
        ]
        var details = ["| Key | " + schedule.map { $0.name }.joined(separator: " | ") + " |",
                       "| --- |" + String(repeating: " ---: |", count: schedule.count)]
        var missing = [String]()
        for key in keys + checks {
            var start = 0
            let levels: [Double?] = schedule.map { trial in
                start += trial.seconds * 2
                return median(samples[(start-8)..<start].compactMap { $0[key] })
            }
            guard levels.contains(where: { $0 != nil }) else { missing.append(key); continue }
            let unit = currents.contains(key) ? "A" : key == "VP0R" ? "V" : "W"
            let label = key.replacingOccurrences(of: "|", with: "\\|")
            let pairs = loads.indices.map { i in
                let work = loads[i].0
                if watts.contains(key), repeatedRise(levels, work: work) { rises[i].append(key) }
                return contrasts(levels, work: work).map(number).joined(separator: " / ")
            }
            changes.append("| \(label) | \(unit) | " + pairs.joined(separator: " | ") + " |")
            details.append("| \(label) | " + levels.map(number).joined(separator: " | ") + " |")
        }
        let rule = "At least 0.1 W above every idle median in both trials"
        report += ["", rule, ""]
        note(rule)
        for (i, load) in loads.enumerated() {
            let names = rises[i].isEmpty ? "none flagged" : rises[i].joined(separator: ", ")
            let line = load.1 + " · " + names
            report.append("- " + line)
            note(line)
        }
        if !missing.isEmpty { report += ["", "Unavailable: " + missing.joined(separator: ", ")] }
        report += changes
        report += ["", "Phase medians at 2 Hz over the final four seconds (minimum three valid polls). Absolute errors use readings from the same poll.", ""]
        return report + details
    }
}

func runTrials(_ controller: Controller, _ probes: [Probe], rails: [String] = [])
    -> (frames: [[String: Double]], source: String, workers: Int, memory: String, batches: [Int]) {
    let schedule = rails.isEmpty ? Trial.schedule : RailStudy.schedule
    let system = ProcessInfo.processInfo
    let workers = rails.isEmpty ? max(1, min(3, system.activeProcessorCount - 1)) : 1
    let source = power()
    if !rails.isEmpty && source == "unknown" { fail("Cannot determine the power source.") }
    func sample() -> [String: Double] {
        var values = [String: Double]()
        for probe in probes { values[probe.key] = controller.read(probe) }
        let maximum = values.values.max()
        if let reason = stopReason(maximum: maximum, nominal: system.thermalState == .nominal,
                                   stablePower: power() == source) {
            fail("Automatic test stopped. \(reason) You can still run a snapshot without workload flags.")
        }
        if !rails.isEmpty {
            values.removeAll(keepingCapacity: true)
            for key in rails { values[key] = controller.rail(key) }
            guard RailStudy.watts.contains(where: { values[$0] != nil }) else { fail("No readable power candidates.") }
        }
        return values
    }

    let screen = Display.screen
    let duration = schedule.reduce(0) { $0 + $1.seconds }
    var elapsed = 0
    note(screen.styled ? "Leave the Mac idle for about \(duration)s. Control-C cancels.\n" :
        "Automatic workload trials · about \(duration)s. Leave the Mac idle. Control-C cancels.")
    _ = sample()
    guard let gpu = MetalWork() else {
        fail("A built-in Metal device and shader compiler are required. Try a snapshot without --auto.")
    }

    let size = rails.isEmpty ? 0 : 32 * 1024 * 1024
    var input = [UInt8](repeating: 1, count: size)
    var destination = [UInt8](repeating: 2, count: size)
    var frames = [[String: Double]]()
    var batches = [Int]()
    for (index, trial) in schedule.enumerated() {
        if !screen.live {
            note("[\(index + 1)/\(schedule.count)] \(trial.name) · \(trial.seconds)s")
        }
        var completed = 0
        let start = system.systemUptime
        let clock = Date()
        for step in 1...(trial.seconds * 2) {
            if step % 2 == 1 {
                screen.tick(trial.name, elapsed: elapsed + step / 2, total: duration)
            }
            let deadline = start + Double(step) / 2
            if trial.work == .idle {
                Thread.sleep(forTimeInterval: max(0, deadline - system.systemUptime))
            } else if trial.work == .gpu && rails.isEmpty {
                completed += gpu.run(until: deadline)
            } else {
                // Preserve v1 temperature recordings. Rail trials use shorter bursts for all loads.
                let burst = rails.isEmpty ? 0.060 : 0.030
                for pulse in 0..<5 {
                    let end = deadline - Double(4 - pulse) / 10
                    let pause = end - burst - system.systemUptime
                    if pause > 0 { Thread.sleep(forTimeInterval: pause) }
                    switch trial.work {
                    case .idle: break
                    case .cpu: exerciseCPU(workers: workers, until: end)
                    case .gpu: completed += gpu.run(until: end)
                    case .copy:
                        while system.systemUptime < end {
                            input.withUnsafeBytes { src in
                                destination.withUnsafeMutableBytes { dst in
                                    _ = memcpy(dst.baseAddress!, src.baseAddress!, size)
                                }
                            }
                            swap(&input, &destination)
                        }
                    }
                }
            }
            let values = sample()
            frames.append(values)
            guard system.systemUptime - deadline < 0.4,
                  abs(Date().timeIntervalSince(clock) - (system.systemUptime - start)) < 1 else {
                fail("Sampling interrupted. Retry with the Mac awake.")
            }
        }
        if trial.work == .gpu {
            guard completed > 0 else { fail("No Metal work completed.") }
            batches.append(completed)
        }
        elapsed += trial.seconds
    }
    if screen.live {
        screen.tick("Complete", elapsed: elapsed, total: duration)
        note("\n")
    }
    return (frames, source, workers, gpu.deviceType, batches)
}

func capture(_ controller: Controller, _ probes: [Probe]) -> Recording {
    let run = runTrials(controller, probes)
    return Recording(probes: probes, source: run.source, workers: run.workers, memory: run.memory,
                     batches: run.batches, frames: run.frames)
}

func render(_ recording: Recording, identity: String, save: Bool = false) -> [String] {
    let probes = recording.probes
    let (frames, samples) = recording.measurements()
    let peak = frames.compactMap { $0.values.max() }.max() ?? 0
    let summary = ResponseSummary(probes, samples, frames: frames)
    let data = rows(probes, samples, summary: summary)
    guard !data.isEmpty else { fail("No stable temperature readings. Try a snapshot instead.") }
    Display.results(summary, save: save)
    let headings = Trial.schedule.map { "\($0.name) (\($0.seconds)s)" }
    let batchCounts = recording.batches.map { String($0) }.joined(separator: ", ")
    let peakText = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), peak)
    let metadata = "\(identity) · Power: \(recording.source) · CPU workers: \(recording.workers) · Metal: \(recording.memory)"
    let workload = "CPU target: 60 ms of work per 100 ms. GPU target: continuous Metal compute."
    var report: [String] = [
        "### FormnilKit automatic sensor report v3",
        "",
        metadata,
        "",
        "\(workload) Completed Metal batches: \(batchCounts). Highest candidate: \(peakText) °C.",
        "",
        "SMC candidates only. Median °C of the final six samples per phase at 2 Hz. Dash = fewer than three valid samples.",
        ""
    ]
    report.append(contentsOf: summary.markdown)
    report.append("| Key | Type | Response | " + headings.joined(separator: " | ") + " |")
    report.append("| --- | --- | --- |" + String(repeating: " ---: |", count: headings.count))
    report.append(contentsOf: data)
    return report
}

func collect(_ phases: [Phase], automatic: Bool, save: Bool, record: Bool, research: Bool = false) {
    let screen = Display.screen
    if !screen.styled { note("Local read-only report. Nothing is uploaded. Press Control-C to cancel.") }
    let host: String
    if record {
        guard !FileManager.default.fileExists(atPath: Recording.filename) else {
            fail("Recording already exists. Move it before starting another test.")
        }
        host = Recording.anonymous
        note(screen.styled ? "Recording locally. Hardware identity omitted." :
            "Recording enabled. The JSON contains unrounded temperatures and workload metadata.")
    } else {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let os = "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
        host = "\(identity("hw.model")) · \(identity("machdep.cpu.brand_string")) · macOS \(os)"
        note(host)
    }
    let unsupported = "No readable SMC temperature candidates. Do not use sudo."
    guard let controller = Controller() else { fail(unsupported) }
    let probes = controller.discover()
    guard !probes.isEmpty else { fail(unsupported) }
    if research {
        let keys = controller.railKeys()
        guard keys.contains(where: RailStudy.watts.contains) else {
            fail("No supported float power keys on this Mac. No workloads started.")
        }
        note("Experimental CPU, GPU and memory trials. Keep power connected or stay on battery.")
        let before = RailStudy.chargingState()
        let run = runTrials(controller, probes, rails: keys)
        let after = RailStudy.chargingState()
        let status = before == after ? before : before + " → " + after
        note("Experimental power readings · unverified")
        let report = RailStudy.render(run.frames, host: host, source: run.source + " (" + status + ")",
                                      workers: run.workers, memory: run.memory, batches: run.batches)
        output(report, kind: "power-" + run.source, save: save)
        return
    }
    if automatic {
        let recording = capture(controller, probes)
        let report = render(recording, identity: host, save: save)
        if record {
            do {
                try recording.export()
                Display.saved(Recording.filename)
            } catch {
                fail("Could not save a validated recording. Check folder permissions and existing files.")
            }
        }
        output(report, kind: "automatic", save: save)
        return
    }
    var samples = [[String: [Double]]]()
    var sources = Set<String>()
    let duration = phases.reduce(0) { $0 + $1.seconds }
    var elapsed = 0
    for phase in phases {
        if screen.live && phases.count == 1 {
            note("Keep the Mac as it is.\n")
        } else {
            note("\(phase.name) · \(phase.seconds)s — \(phase.prompt)")
        }
        var readings = [String: [Double]]()
        let start = ProcessInfo.processInfo.systemUptime
        for tick in 0..<phase.seconds {
            screen.tick(phase.name, elapsed: elapsed + tick, total: duration)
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
        screen.clearProgress()
        elapsed += phase.seconds
        samples.append(readings)
    }
    if screen.live {
        screen.tick("Complete", elapsed: elapsed, total: duration)
        note("\n")
    }
    let data = rows(probes, samples)
    guard !data.isEmpty else { fail(unsupported) }
    let headings = phases.map { "\($0.name) (\($0.seconds)s)" }
    let report = [
        "### FormnilKit sensor report v1",
        "",
        "\(host) · Power: \(sources.sorted().joined(separator: ", "))",
        "",
        "SMC candidates only. Median °C over the last 5 seconds of each phase, 1 Hz. Dash = fewer than 3 valid readings.",
        "",
        "| Key | Type | " + headings.joined(separator: " | ") + " |",
        "| --- | --- |" + String(repeating: " ---: |", count: phases.count)
    ] + data
    if screen.styled && save { note(screen.pair("Readable keys", String(data.count)) + "\n") }
    output(report, kind: phases.count == 1 ? "snapshot" : "comparison", save: save)
}

enum Sharing {
    static let form = "https://github.com/formnil/formnilkit/issues/new?template=sensor.yml"
    static let interactive = isatty(STDOUT_FILENO) == 1 && isatty(STDERR_FILENO) == 1
        && ProcessInfo.processInfo.environment["CI"] == nil

    static func instructions(file: String?) -> String {
        var lines = ["Nothing uploaded. GitHub issues are public."]
        if let file {
            lines.append("Review the file, then copy it with")
            lines.append("pbcopy < " + file)
        }
        lines.append("Paste into “SensorReport output”")
        lines.append(form)
        return lines.joined(separator: "\n")
    }

    static func printReport(_ markdown: String) {
        if interactive { note("\nCopy the Markdown below ↓") }
        FileHandle.standardOutput.write(Data(markdown.utf8))
        if interactive { note("↑ Stop copying here\n") }
    }
}

func output(_ report: [String], kind: String, save: Bool) {
    let markdown = report.joined(separator: "\n") + "\n"
    let filename = "FormnilKit-\(kind).md"
    var saved = false
    if save {
        do {
            try Data(markdown.utf8).write(to: URL(fileURLWithPath: filename), options: .withoutOverwriting)
            Display.saved(filename)
            saved = true
        } catch {
            note(Display.screen.status("Error", "Could not create \(filename). Existing files are preserved. Printing the report instead."))
        }
    }
    if !saved { Sharing.printReport(markdown) }
    if Sharing.interactive {
        note(Sharing.instructions(file: saved ? filename : nil))
    } else {
        note("Done. Review the report before sharing.")
    }
    if save && !saved { exit(1) }
}

#if SELF_TEST
func check(_ condition: Bool) { precondition(condition) }
func checkRailStudy() {
    let schedule = RailStudy.schedule
    check(schedule.reduce(0) { $0 + $1.seconds } == 124)
    check(RailStudy.keys.count == Set(RailStudy.keys).count)
    check(RailStudy.keys.allSatisfy { $0.utf8.count == 4 })
    check(RailStudy.decode([0, 0, 0, 0]) == 0)
    check(RailStudy.decode([0, 0, 128, 191]) == -1)
    check(RailStudy.decode([0, 0, 128, 127]) == nil)
    check(RailStudy.decode([0, 0, 192, 127]) == nil)
    check(RailStudy.decode([0, 1]) == nil)
    check(RailStudy.derived(["PMVR": 1, "IPBR": 1]).isEmpty)
    let derived = RailStudy.derived(["PMVR": 12, "PMVC": 11.4, "PPBR": 6,
                                     "VP0R": 12, "IMVR": 1, "IPBR": 0.5, "IMVC": 3])
    check(abs((derived["PMVR − PMVC"] ?? 0) - 0.6) < 0.00001)
    check(derived["|PMVR − VP0R × IMVR|"] == 0)
    check(derived["|PPBR − VP0R × IPBR|"] == 0)
    check((derived["|PMVC − 3.8 × IMVC|"] ?? 1) < 0.00001)
    let levels: [Double?] = [1, 3, 4, 5, 3, 2, nil, 4, 5, 7, 3, 9, 1]
    check(RailStudy.contrasts(levels, work: .cpu) == [2, nil])
    check(RailStudy.contrasts(levels, work: .gpu) == [1, -1])
    check(RailStudy.contrasts(levels, work: .copy) == [2, 6])
    check(!RailStudy.repeatedRise(levels, work: .copy))
    var peaks = schedule.map { $0.work == .gpu ? 2.0 : 1.0 } as [Double?]
    check(RailStudy.repeatedRise(peaks, work: .gpu))
    peaks[3] = 1.05
    check(!RailStudy.repeatedRise(peaks, work: .gpu))
    peaks[3] = 2
    peaks[0] = 3
    check(!RailStudy.repeatedRise(peaks, work: .gpu))
    var frames = [[String: Double]]()
    for trial in schedule {
        let load = trial.work == .cpu ? 4.0 : 1.0
        frames += Array(repeating: ["PMVR": 99.0], count: trial.seconds * 2 - 8)
        frames += Array(repeating: ["PMVR": load, "PMVC": 1, "PPBR": 0, "IPBR": 0, "VP0R": 12], count: 8)
    }
    let report = RailStudy.render(frames, host: "Test", source: "AC", workers: 1, memory: "test", batches: [1, 2])
    check(report.contains("- CPU · PMVR"))
    check(report.contains("- GPU · none flagged"))
    check(report.contains(where: { $0.hasPrefix("| PMVR | W | 3.0000 / 3.0000 |") }))
    check(report.contains(where: { $0.hasPrefix("| PMVR − PMVC | W | 3.0000 / 3.0000 |") }))
    check(report.contains(where: { $0.hasPrefix("| PPBR | W | 0.0000 / 0.0000 |") }))
    check(report.contains(where: { $0.contains("Unavailable: PSTR") }))
    check(report.contains(where: { $0.contains("**Unverified.**") }))
}
checkRailStudy()

func checkMenu() {
    var picker = ReportMenu()
    check(picker.arguments() == ["--snapshot", "--save"])
    picker.move(-1)
    check(picker.arguments(file: "sample.json") == ["--replay", "sample.json", "--save"])
    picker.move(1)
    check(picker.mode == .snapshot)
    picker.save = false
    picker.select(.automatic)
    picker.record = true
    check(picker.arguments() == ["--auto", "--record"])
    picker.select(.power)
    check(!picker.record && picker.arguments() == ["--power"])
    picker.select(.comparison)
    check(picker.arguments() == ["--compare"])
    let terminal = FormnilTerminal(styled: true, colored: false, live: true, columns: 61)
    let height = picker.lines(terminal).count
    for mode in ReportMenu.Mode.allCases {
        picker.select(mode)
        let lines = picker.lines(terminal)
        check(lines.count == height)
        check(lines.allSatisfy { $0.count <= 60 && !$0.contains("\n") && !$0.contains("\u{1B}") })
        check(lines.filter { $0.hasPrefix(" ›") }.count == 1)
    }
}
checkMenu()
check(!Sharing.instructions(file: nil).contains("pbcopy"))
for kind in ["automatic", "snapshot", "comparison", "replay", "power-AC", "power-battery"] {
    let filename = "FormnilKit-\(kind).md"
    let guide = Sharing.instructions(file: filename)
    check(guide.contains("pbcopy < " + filename) && guide.contains(Sharing.form))
    check(!guide.contains(".json"))
}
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
let cpu: [Double?] = [30, 36, 31, 33, 32, 33, 34, 40, 30]
let gpu: [Double?] = [30, 31, 32, 40, 33, 43, 34, 35, 37]
let weak: [Double?] = [30, 35.99, 31, 33, 32, 33, 34, 40, 30]
let mixed: [Double?] = [30, 40, 31, 39, 32, 33, 34, 44, 30]
check(ResponseSummary.Contrast(cpu).response == .cpu)
check(ResponseSummary.Contrast(gpu).response == .gpu)
check(ResponseSummary.Contrast(weak).response == .inconclusive)
check(ResponseSummary.Contrast(mixed).response == .inconclusive)
check(ResponseSummary.Contrast([]).response == .incomplete)
let trace: [Double?] = (0..<40).map { Double($0) }
let peer: [Double?] = (0..<40).map { Double($0) + 0.5 }
let remote: [Double?] = (0..<40).map { Double($0) + 5 }
check(ResponseSummary.screen([cpu, cpu, cpu], traces: [trace, peer, remote]) == [.cpu, .cpu, .isolated])
check(ResponseSummary.screen([gpu, gpu], traces: [peer, trace]) == [.gpu, .gpu])
check(ResponseSummary.screen([cpu, cpu], traces: [trace, trace]) == [.shared, .shared])
check(ResponseSummary.screen([cpu, gpu], traces: [trace, peer]) == [.isolated, .isolated])
check(ResponseSummary.screen([gpu], traces: [[]]) == [.incomplete])
let simulated = cpu.map { value in
    ["Tp00": Array(repeating: value!, count: 6), "Ta00": Array(repeating: value! + 0.5, count: 6)]
}
let summary = ResponseSummary(fixture, simulated, frames: (0..<40).map { ["Tp00": Double($0), "Ta00": Double($0)+0.5] })
check(summary.cpu.count == 2 && summary.gpu.isEmpty)
check(summary.terminal.contains("CPU-responsive (2): Tp00 Ta00"))
check(rows(fixture, simulated, summary: summary)[0].contains("| CPU-responsive |"))
// Generate an independent nine-phase recording, including a missing sample.
// No sensor connection or Metal device is needed in CI.
func checkReplay(cpu: [Double?], fixture: [Probe]) throws {
    var frames = [[String: Double]]()
    for (i, phase) in Trial.schedule.enumerated() {
        for tick in 0..<(phase.seconds * 2) {
            let value = cpu[i]! + Double(tick) / 1024 + (phase.work == .cpu ? 1 : 0)
            var row = ["Tp00": value, "Ta00": value + 0.5]
            if i == 1 && tick == 10 { row.removeValue(forKey: "Ta00") }
            frames.append(row)
        }
    }
    let live = Recording(probes: fixture, source: "AC", workers: 2, memory: "unified memory",
                         batches: [100, 102], frames: frames)
    let data = try JSONEncoder().encode(live)
    let decoded = try Recording.decode(data)
    check(live == decoded)
    let samples = decoded.measurements()
    check(samples.frames == frames)
    check(samples.phases.count == 9 && samples.phases[1]["Ta00"]?.count == 5)
    check(samples.phases[1]["Tp00"]?.first == 37 + 6.0 / 1024)
    let first = render(live, identity: Recording.anonymous)
    let second = render(decoded, identity: Recording.anonymous)
    check(first == second && first.contains("- CPU-responsive (2): `Tp00` `Ta00`"))
    let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    let allowed: Set<String> = ["version", "sampleHz", "phaseSeconds", "probes", "source",
                                "workers", "memory", "batches", "samples"]
    check(Set(json.keys) == allowed)
    for probe in json["probes"] as! [[String: Any]] {
        check(Set(probe.keys) == ["key", "encoding"])
    }
    let badFields: [String: Any] = [
        "version": 2, "sampleHz": 0, "source": "unknown host", "workers": -1,
        "probes": [["key": "Tp00", "encoding": "flt "], ["key": "Tp00", "encoding": "flt "]],
        "samples": Array(live.samples.dropLast()), "phaseSeconds": [92], "batches": [0, 0]
    ]
    for (key, value) in badFields {
        var bad = json
        bad[key] = value
        let invalid = try JSONSerialization.data(withJSONObject: bad)
        check((try? Recording.decode(invalid)) == nil)
    }
    check((try? Recording.decode(Data(data.prefix(16)))) == nil)
}
try checkReplay(cpu: cpu, fixture: fixture)
// Check cell counts without ANSI styling, independent of the CI runner's TTY.
for width in 24...120 {
    let compact = FormnilTerminal(styled: true, colored: false, live: false, columns: width)
    let banner = compact.header(symbol: "<>", product: "FormnilKit", tool: "SensorReport", detail: "Automatic")
    check(!banner.contains("\u{1B}"))
    check(banner.contains("██") == (width > FormnilTerminal.markWidth))
    check(banner.split(separator: "\n").allSatisfy { $0.count < width })
    for second in [0, 1, 63, 92] {
        let line = compact.progress("Baseline 2", elapsed: second, total: 92, width: width)
        check(line.count < width && line.contains("%"))
    }
}
let plain = FormnilTerminal(styled: false, colored: false, live: false, columns: 80)
check(plain.header(symbol: "<>", product: "FormnilKit", tool: "SensorReport", detail: "Replay").isEmpty)
print("SensorReport checks passed")
#else
let supplied = CommandLine.arguments.dropFirst().filter { $0 != "--plain" }
let terminalInput = Sharing.interactive && isatty(STDIN_FILENO) == 1
let menu = supplied == ["--menu"] || (CommandLine.arguments.count == 1 && terminalInput)
if menu && !terminalInput {
    fail("The menu needs an interactive terminal. Use --help for direct commands.")
}
let arguments = menu ? ReportMenu.choose() : supplied
let options = Set(arguments)
if options == ["--help"] {
    Display.start("Usage")
    print("""
    swift SensorReport.swift [--menu]
    swift SensorReport.swift [--snapshot | --auto [--record] | --compare | --power] [--save]
    swift SensorReport.swift --replay FILE [--save]
    --plain disables interactive styling and progress updates.
    --record writes FormnilKit-recording.json and omits hardware identity from both outputs.
    --replay scores the JSON offline. Add --save for FormnilKit-replay.md.
    No flags opens the menu in Terminal. Redirected output and --plain keep the 5s snapshot.
    --snapshot: 5s passive scan. --compare: 40s guided comparison with your own activity.
    --auto runs two CPU and two GPU trials in about 92s and summarizes responses.
    --power runs 124s of experimental rail tests. --save writes FormnilKit-power-SOURCE.md.
    --save creates FormnilKit-automatic.md, FormnilKit-snapshot.md or FormnilKit-comparison.md.
    Otherwise prints Markdown. No uploads. Never run with sudo.
    """)
} else if arguments.count == options.count && (options == ["--power"] || options == ["--power", "--save"]) {
    if !menu { Display.start("Power research") }
    collect([], automatic: false, save: options.contains("--save"), record: false, research: true)
} else if arguments.first == "--replay", arguments.count == 2 || arguments.count == 3,
          !arguments[1].hasPrefix("--"), arguments.count == 2 || arguments[2] == "--save" {
    if !menu { Display.start("Replay") }
    replay(arguments[1], save: arguments.count == 3)
} else if arguments.count == options.count,
          options.isSubset(of: ["--compare", "--auto", "--save", "--record", "--snapshot"]),
          !options.contains("--snapshot") || options.isSubset(of: ["--snapshot", "--save"]),
          !options.isSuperset(of: ["--compare", "--auto"]),
          !options.contains("--record") || options.contains("--auto") {
    let mode = options.contains("--compare") ? "Comparison" : "Snapshot"
    if !menu { Display.start(options.contains("--auto") ? "Automatic" : mode) }
    if options.contains("--save") && options.contains("--record") &&
        FileManager.default.fileExists(atPath: "FormnilKit-automatic.md") {
        fail("Automatic report already exists. Move it before recording again.")
    }
    collect(options.contains("--compare") ? comparison : snapshot, automatic: options.contains("--auto"),
            save: options.contains("--save"), record: options.contains("--record"))
} else {
    fail("Use --help for options.")
}
#endif
