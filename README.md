# FormnilKit

Look up a Mac model, map a temperature key to a component and check the evidence behind the label. FormnilKit is a Swift 6 catalog for macOS 14 and later with no package dependencies. It reads two system identity strings on request. You supply any sensor readings or USB observations.

## Use

Add `.package(path: "../formnilkit")` to your SwiftPM dependencies and `.product(name: "FormnilKit", package: "formnilkit")` to the consuming target. For a versioned Git dependency, use the repository URL and `exact: "0.1.0"`.

```swift
import FormnilKit

let mac = Machine.current
let name = HardwareCatalog.models[mac.model]?.name ?? mac.model
let key = "TW0P"
if let zone = mac.sensors?.zone(for: key), let source = mac.source(for: key) {
    print(name, zone.rawValue, mac.evidence(for: key).rawValue, source.title)
}
```

## Coverage in 0.1.0

The [identity list](Sources/FormnilKit/Catalog/Models.swift) has 64 model identifiers. Only the combinations below have SMC mappings. Counts refer to assignments per configuration. They do not predict how many live sensors a Mac will expose.

| Model | Processor | Verified | Documented |
| --- | --- | ---: | ---: |
| Mac14,2 | Apple M2 | 10 | 3 |
| Mac14,7 | Apple M2 | 11 | 4 |
| Mac14,9 | Apple M2 Pro | 22 | 4 |
| Mac15,12 | Apple M3 | 6 | 4 |
| Mac15,3 | Apple M3 | 19 | 4 |
| Mac16,1 | Apple M4 | 11 | 3 |
| Mac16,12 | Apple M4 | 22 | 3 |
| MacBookAir10,1 | Apple M1 | 3 | 2 |
| MacBookAir6,1 | Intel(R) Core(TM) i5-4260U CPU @ 1.40GHz | 5 | 2 |
| MacBookPro11,3 | Intel(R) Core(TM) i7-4980HQ CPU @ 2.80GHz | 10 | 2 |
| MacBookPro14,3 | Intel(R) Core(TM) i7-7820HQ CPU @ 2.90GHz | 13 | 1 |
| MacBookPro15,1 | Intel(R) Core(TM) i9-9880H CPU @ 2.30GHz | 11 | 2 |
| MacBookPro15,2 | Intel(R) Core(TM) i7-8559U CPU @ 2.70GHz | 7 | 2 |
| MacBookPro17,1 | Apple M1 | 0 | 4 |
| MacBookPro18,3 | Apple M1 Pro | 12 | 3 |
| Mac17,2 | Apple M5 | 33 | 5 |

## Evidence and limits

Every temperature label follows the same policy on every Mac. A valid live sample establishes that a reading exists. Its evidence level describes the component assignment.

| Evidence | Basis | Use |
| --- | --- | --- |
| Verified | Exact configuration load test, repeated match to a named gauge or explicit macOS temperature service name | Sensors, history, status and visualization |
| Documented | Published label for an observed key or a repeatable association below the verification threshold | Sensors only |
| Unknown | No matching evidence | No component assignment or automatic probing |

Check evidence before using a zone in a peak or a warning. A documented key can have a zone. Unknown keys have no source.

- **Identity** comes from explicit entries in [MacBook Pro](https://support.apple.com/en-us/108052), [MacBook Air](https://support.apple.com/en-us/102869), [Mac Studio](https://support.apple.com/en-us/102231) and [Neo](https://everymac.com/systems/apple/macbook-neo/specs/macbook-neo-a18-pro-6-core-cpu-5-core-gpu-13-2026-specs.html) lists. A name alone authorizes no layout or sensor. Identity and sensor coverage are independent.
- **SMC** requires exact matches for both hw.model and machdep.cpu.brand_string. The [pinned FixStat catalog](https://github.com/Lapsely/fixstat/blob/aee32274cb92484bdd16bf621474d8a1b653498a/SensorMaps/sensor-map.json) supplies 162 verified mappings including the Wi-Fi load test on MacBookAir10,1. Another 43 exact configuration entries use FixStat’s own estimated battery, storage and Wi-Fi associations. The importer checks the observed SMC key, component ID and group. These estimates remain Documented and excluded from verified peaks. Together these cover 15 configurations. Chip defaults, unmatched estimates and HID aliases are excluded. Model and processor matching cannot distinguish undocumented board or firmware revisions.
- **Mac17,2 with Apple M5** uses [FORMNIL workload measurements](Tools/Mac17-2.md) for 8 CPU and 23 GPU keys. These are zone associations on one configuration. A [follow-up on the efficiency cluster](Tools/Mac17-2-efficiency.md) documents Te04, Te08 and Te0C as efficiency-associated. The numbers identify probes only. Seven other candidates remain unassigned. [Peripheral measurements](Tools/Mac17-2-peripherals.md) verify TB1T and TB2T against named battery gauges. TH0x is a documented storage association. Two [local upload trials](Tools/Mac17-2-peripherals.md#wi-fi) support a documented Wi-Fi association for TW0P.
- **HID** uses complete temperature product names from the OS, including numeric suffixes where applicable. Use HardwareCatalog.hidZone(_:) for these names.
- **Illustration** requires a separate layout match. The [single fan service reference](https://support.apple.com/en-us/123173) and [bottom-off photograph](https://www.notebookcheck.net/fileadmin/_processed_/9/5/csm_macbook_pro_14_m5_case_13_39716d02cd.jpg) cover the base 14-inch M5. Motion requires a reported count of one and a valid channel zero reading. Other machines can report indexed speeds without placement.
- **USB** is a pure resolver for previously checked direct USB 2 routes. The same receiver was physically moved between the three sockets of a Mac17,2 running 27.2.1. Match the direct host and child location IDs, both port numbers, HPM node and firmware location. The right socket reported port 4 and ordinal 3. The caller must join the host path to a unique controller and validate port type and number first. No polling, device inventory, hub support, bandwidth or wattage estimates are included.

## Development and license

Run `swift test` offline. See [contributing](CONTRIBUTING.md) for the import procedure and evidence requirements. Distributed under [MIT](LICENSE). Include the [FixStat license](FixStat-LICENSE.txt) as described in [third-party notices](THIRD_PARTY_NOTICES.md).
