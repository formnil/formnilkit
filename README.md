# <img src="logo.svg" width="36" height="36" align="absmiddle" alt=""> FormnilKit

Map Mac temperature sensor keys to components in Swift. Your app supplies the readings. FormnilKit tells you what each key means on that Mac and how strong the evidence is.

[Install](#swift-package) · [Browse by Mac](#sensor-mappings) · [Collect readings](CONTRIBUTING.md#collect-sensor-readings) · [Report a Mac](https://github.com/formnil/formnilkit/issues/new?template=hardware.yml) · [Evidence](#evidence)

## Same key, different evidence

Both of these Macs use an M2. The storage key `TH0x` has stronger evidence on the Air. Try this on any Mac, even one outside the catalog.

```swift
import FormnilKit

for model in ["Mac14,2", "Mac14,7"] {
    let mac = Machine(model: model, processor: "Apple M2")
    if let zone = mac.sensors?.zone(for: "TH0x"), let source = mac.source(for: "TH0x") {
        print(model, zone.rawValue, source.evidence.rawValue, source.title, separator: " · ")
    }
}
```

```text
Mac14,2 · Storage · Verified · FixStat load test
Mac14,7 · Storage · Documented · FixStat · estimated association
```

**Coverage is partial.** All current SMC maps are for MacBooks. The [M3 MacBook Air](#mac15-12-apple-m3) has GPU keys but no CPU keys. The [13-inch M1 MacBook Pro](#macbookpro17-1-apple-m1) has documented assignments only. [Request coverage for another Mac](CONTRIBUTING.md#report-a-mac-without-writing-code) with three system values. No Swift or sensor tools required.

## Swift package

Requires Swift 6 and macOS 14 or later. There are no external package dependencies. Add the first line to your package dependencies and the second to the consuming target’s dependencies.

```swift
.package(url: "https://github.com/formnil/formnilkit.git", exact: "0.1.0")
.product(name: "FormnilKit", package: "formnilkit")
```

### Find verified CPU keys on this Mac

A component can contain both verified and documented keys. Filter by evidence before calculating a peak. If none qualify, show an unavailable state instead of treating missing data as zero.

```swift
import FormnilKit

let mac = Machine.current
if let map = mac.sensors {
    let keys = (map.keys[.cpu] ?? []).filter { mac.evidence(for: $0) == .verified }
    print(keys.isEmpty ? "No verified CPU keys" : keys.sorted().joined(separator: ", "))
} else {
    print("No SMC map for", mac.model, mac.processor)
}
```

## Collect readings on another Mac

The optional [SensorReport tool](Tools/SensorReport.swift) discovers candidate temperature keys even when your Mac has no catalog entry. It runs separately from the library. From a checkout with Swift installed, run the following command.

```sh
swift Tools/SensorReport.swift --auto --save
```

Leave the Mac idle for about 92 seconds. SensorReport runs two CPU trials and two Metal GPU trials, then compares each reading with its idle baseline. Here’s an illustrative Terminal summary.

```text
Workload responses · 9 keys
CPU-responsive (2): Tp00 Tp04
GPU-responsive (2): Tg04 Tg0C
Secondary responses: 1 · Possible aliases: 2
Inconclusive: 1 · Incomplete: 1
Workload responses alone cannot identify a sensor’s physical location.
```

The same summary and rounded phase medians are in `FormnilKit-automatic.md`. Review the file, then run `pbcopy < FormnilKit-automatic.md` to copy it. Paste into **SensorReport output** in the [public issue form](https://github.com/formnil/formnilkit/issues/new?template=sensor.yml). Nothing is uploaded automatically. Omit `--auto` for a passive five-second snapshot.

For an optional replayable dataset, run `swift Tools/SensorReport.swift --auto --record --save`. This omits hardware identity from the report and saves a separate JSON file containing unrounded readings. [Review the privacy details and replay commands](CONTRIBUTING.md#record-and-replay).

[Download and run without cloning](CONTRIBUTING.md#collect-sensor-readings) · [Example report](CONTRIBUTING.md#example-report) · [Submit readings](https://github.com/formnil/formnilkit/issues/new?template=sensor.yml)

## Sensor mappings

Match **both** the model ID and processor string. Run this in Terminal to see yours.

```sh
sysctl -n hw.model machdep.cpu.brand_string
```

**Verified** means a controlled test or named gauge supports the assignment. **Documented** means there is evidence for an association, with less certainty. A dash means there are no mapped keys in that column. Keys are case-sensitive and identify probes. Their names cannot establish core numbers.

<!-- catalog:start -->

**16 configurations** · 195 verified assignments · 48 documented assignments

[FixStat](THIRD_PARTY_NOTICES.md) supplies 162 of the 195 verified assignments and 43 of the 48 documented assignments. See [measurement reports](#evidence) for the remaining entries.

| Mac | Processor | Model ID | Verified | Documented |
| --- | --- | --- | ---: | ---: |
| [MacBook Air](#macbookair10-1-apple-m1) | Apple M1 | `MacBookAir10,1` | 3 | 2 |
| [MacBook Air](#mac14-2-apple-m2) | Apple M2 | `Mac14,2` | 10 | 3 |
| [MacBook Air 11″](#macbookair6-1-intel-r-core-tm-i5-4260u-cpu-1-40ghz) | Intel(R) Core(TM) i5-4260U CPU @ 1.40GHz | `MacBookAir6,1` | 5 | 2 |
| [MacBook Air 13″](#mac15-12-apple-m3) | Apple M3 | `Mac15,12` | 6 | 4 |
| [MacBook Air 13″](#mac16-12-apple-m4) | Apple M4 | `Mac16,12` | 22 | 3 |
| [MacBook Pro 13″](#macbookpro17-1-apple-m1) | Apple M1 | `MacBookPro17,1` | 0 | 4 |
| [MacBook Pro 13″](#mac14-7-apple-m2) | Apple M2 | `Mac14,7` | 11 | 4 |
| [MacBook Pro 13″](#macbookpro15-2-intel-r-core-tm-i7-8559u-cpu-2-70ghz) | Intel(R) Core(TM) i7-8559U CPU @ 2.70GHz | `MacBookPro15,2` | 7 | 2 |
| [MacBook Pro 14″](#macbookpro18-3-apple-m1-pro) | Apple M1 Pro | `MacBookPro18,3` | 12 | 3 |
| [MacBook Pro 14″](#mac14-9-apple-m2-pro) | Apple M2 Pro | `Mac14,9` | 22 | 4 |
| [MacBook Pro 14″](#mac15-3-apple-m3) | Apple M3 | `Mac15,3` | 19 | 4 |
| [MacBook Pro 14″](#mac16-1-apple-m4) | Apple M4 | `Mac16,1` | 11 | 3 |
| [MacBook Pro 14″](#mac17-2-apple-m5) | Apple M5 | `Mac17,2` | 33 | 5 |
| [MacBook Pro 15″](#macbookpro11-3-intel-r-core-tm-i7-4980hq-cpu-2-80ghz) | Intel(R) Core(TM) i7-4980HQ CPU @ 2.80GHz | `MacBookPro11,3` | 10 | 2 |
| [MacBook Pro 15″](#macbookpro14-3-intel-r-core-tm-i7-7820hq-cpu-2-90ghz) | Intel(R) Core(TM) i7-7820HQ CPU @ 2.90GHz | `MacBookPro14,3` | 13 | 1 |
| [MacBook Pro 15″](#macbookpro15-1-intel-r-core-tm-i9-9880h-cpu-2-30ghz) | Intel(R) Core(TM) i9-9880H CPU @ 2.30GHz | `MacBookPro15,1` | 11 | 2 |

<a name="macbookair10-1-apple-m1"></a>

### MacBook Air · Apple M1

`MacBookAir10,1` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| Battery | — | `TB1T` `TB2T` |
| Storage | `TH0T` `TH0x` | — |
| Wi-Fi | `TW0P` | — |

<a name="mac14-2-apple-m2"></a>

### MacBook Air · Apple M2

`Mac14,2` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| CPU | `Tp01` `Tp05` `Tp0D` `Tp0n` `Tp0r` | — |
| GPU | `Tg0f` `Tg0n` `Tg0r` | — |
| Battery | — | `TB1T` `TB2T` |
| Storage | `TH0T` `TH0x` | — |
| Wi-Fi | — | `TW0P` |

<a name="macbookair6-1-intel-r-core-tm-i5-4260u-cpu-1-40ghz"></a>

### MacBook Air 11″ · Intel(R) Core(TM) i5-4260U CPU @ 1.40GHz

`MacBookAir6,1` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| CPU | `TC0E` `TC0F` `TC0P` `TC1C` `TC2C` | — |
| Battery | — | `TB1T` |
| Wi-Fi | — | `TW0P` |

<a name="mac15-12-apple-m3"></a>

### MacBook Air 13″ · Apple M3

`Mac15,12` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| GPU | `Tg0D` `Tg0P` `Tg0X` `Tg0b` `Tg0j` `Tg0v` | — |
| Battery | — | `TB1T` `TB2T` |
| Storage | — | `TH0x` |
| Wi-Fi | — | `TW0P` |

<a name="mac16-12-apple-m4"></a>

### MacBook Air 13″ · Apple M4

`Mac16,12` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| CPU | `Te05` `Te09` `Te0H` `Tp01` `Tp05` `Tp09` `Tp0D` `Tp0V` `Tp0Y` `Tp0b` `Tp0e` | — |
| GPU | `Tg0D` `Tg0H` `Tg0L` `Tg0P` `Tg0V` `Tg0Y` `Tg0e` `Tg0k` `Tg0n` | — |
| Battery | — | `TB1T` `TB2T` |
| Storage | `TH0T` `TH0x` | — |
| Wi-Fi | — | `TW0P` |

<a name="macbookpro17-1-apple-m1"></a>

### MacBook Pro 13″ · Apple M1

`MacBookPro17,1` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| Battery | — | `TB1T` `TB2T` |
| Storage | — | `TH0x` |
| Wi-Fi | — | `TW0P` |

<a name="mac14-7-apple-m2"></a>

### MacBook Pro 13″ · Apple M2

`Mac14,7` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| CPU | `Tp01` `Tp05` `Tp09` `Tp0D` `Tp0f` `Tp0j` `Tp0n` `Tp0r` | — |
| GPU | `Tg0f` `Tg0n` `Tg0r` | — |
| Battery | — | `TB1T` `TB2T` |
| Storage | — | `TH0x` |
| Wi-Fi | — | `TW0P` |

<a name="macbookpro15-2-intel-r-core-tm-i7-8559u-cpu-2-70ghz"></a>

### MacBook Pro 13″ · Intel(R) Core(TM) i7-8559U CPU @ 2.70GHz

`MacBookPro15,2` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| CPU | `TC0E` `TC0F` `TC1C` `TC2C` `TC3C` `TC4C` | — |
| GPU | `TCGC` | — |
| Battery | — | `TB1T` |
| Wi-Fi | — | `TW0P` |

<a name="macbookpro18-3-apple-m1-pro"></a>

### MacBook Pro 14″ · Apple M1 Pro

`MacBookPro18,3` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| CPU | `Te01` `Tp01` `Tp05` `Tp09` `Tp0D` `Tp0H` `Tp0L` `Tp0P` `Tp0T` `Tp0X` `Tp0b` | — |
| Battery | — | `TB1T` `TB2T` |
| Storage | `TH0x` | — |
| Wi-Fi | — | `TW0P` |

<a name="mac14-9-apple-m2-pro"></a>

### MacBook Pro 14″ · Apple M2 Pro

`Mac14,9` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| CPU | `Te05` `Tp01` `Tp05` `Tp09` `Tp0D` `Tp0X` `Tp0b` `Tp17` `Tp1B` `Tp1F` `Tp1J` `Tp1N` `Tp1h` `Tp1l` `Tp1p` `Tp1t` `Tp2H` | — |
| GPU | `Tg0X` `Tg0f` `Tg0j` `Tg1h` `Tg1l` | — |
| Battery | — | `TB1T` `TB2T` |
| Storage | — | `TH0x` |
| Wi-Fi | — | `TW0P` |

<a name="mac15-3-apple-m3"></a>

### MacBook Pro 14″ · Apple M3

`Mac15,3` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| CPU | `Tp01` `Tp05` `Tp09` `Tp0D` `Tp0H` `Tp0L` `Tp0P` `Tp0T` `Tp0j` `Tp0n` `Tp0r` `Tp0v` `Tp0z` | — |
| GPU | `Tg0D` `Tg0P` `Tg0X` `Tg0b` `Tg0j` `Tg0v` | — |
| Battery | — | `TB1T` `TB2T` |
| Storage | — | `TH0x` |
| Wi-Fi | — | `TW0P` |

<a name="mac16-1-apple-m4"></a>

### MacBook Pro 14″ · Apple M4

`Mac16,1` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| CPU | `Tp05` | — |
| GPU | `Tg0D` `Tg0H` `Tg0L` `Tg0P` `Tg0V` `Tg0Y` `Tg0e` `Tg0k` `Tg0n` | — |
| Battery | — | `TB1T` `TB2T` |
| Storage | `TH0x` | — |
| Wi-Fi | — | `TW0P` |

<a name="mac17-2-apple-m5"></a>

### MacBook Pro 14″ · Apple M5

`Mac17,2` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| CPU | `Tp00` `Tp04` `Tp0C` `Tp0G` `Tp0O` `Tp0R` `Tp0X` `Tp0a` | `Te04` `Te08` `Te0C` |
| GPU | `Tg04` `Tg0C` `Tg0G` `Tg0K` `Tg0O` `Tg0R` `Tg0U` `Tg0X` `Tg0d` `Tg0g` `Tg0j` `Tg0m` `Tg0p` `Tg12` `Tg16` `Tg1A` `Tg1I` `Tg1M` `Tg1Y` `Tg1c` `Tg1g` `Tg1o` `Tg1s` | — |
| Battery | `TB1T` `TB2T` | — |
| Storage | — | `TH0x` |
| Wi-Fi | — | `TW0P` |

<a name="macbookpro11-3-intel-r-core-tm-i7-4980hq-cpu-2-80ghz"></a>

### MacBook Pro 15″ · Intel(R) Core(TM) i7-4980HQ CPU @ 2.80GHz

`MacBookPro11,3` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| CPU | `TC0E` `TC0F` `TC0P` `TC1C` `TC2C` `TC3C` `TC4C` | — |
| GPU | `TCGC` `TG0D` `TG0P` | — |
| Battery | — | `TB1T` |
| Wi-Fi | — | `TW0P` |

<a name="macbookpro14-3-intel-r-core-tm-i7-7820hq-cpu-2-90ghz"></a>

### MacBook Pro 15″ · Intel(R) Core(TM) i7-7820HQ CPU @ 2.90GHz

`MacBookPro14,3` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| CPU | `TC0E` `TC0F` `TC0P` `TC1C` `TC2C` `TC3C` `TC4C` | — |
| GPU | `TG0D` `TG0F` `TG0P` | — |
| Battery | `TB0T` `TB1T` `TB2T` | — |
| Wi-Fi | — | `TW0P` |

<a name="macbookpro15-1-intel-r-core-tm-i9-9880h-cpu-2-30ghz"></a>

### MacBook Pro 15″ · Intel(R) Core(TM) i9-9880H CPU @ 2.30GHz

`MacBookPro15,1` · [All models](#sensor-mappings)

| Component | Verified | Documented |
| --- | --- | --- |
| CPU | `TC0E` `TC0F` `TC0P` `TC1C` `TC2C` `TC3C` `TC4C` `TC5C` `TC6C` `TC7C` `TC8C` | — |
| Battery | — | `TB1T` |
| Wi-Fi | — | `TW0P` |

<!-- catalog:end -->

## Evidence

The catalog recognizes more [model identities](Sources/FormnilKit/Catalog/Models.swift) than it has sensor maps for. A missing match returns `nil`. Unassigned keys remain unknown. An assignment does not guarantee a live reading on every board or firmware revision. For alerts or peak temperatures, use verified readings only.

- [FixStat](https://github.com/Lapsely/fixstat/blob/aee32274cb92484bdd16bf621474d8a1b653498a/SensorMaps/sensor-map.json) supplies exact-configuration mappings. The importer keeps estimates in the documented column and excludes chip defaults.
- [Workload comparisons](Tools/Mac17-2.md), [efficiency cluster trials](Tools/Mac17-2-efficiency.md) and [battery, storage and Wi-Fi observations](Tools/Mac17-2-peripherals.md) cover the base M5 MacBook Pro. Seven ambiguous probes remain unassigned.
- For a named macOS HID temperature service, pass the complete product name to `HardwareCatalog.hidZone(_:)`. These names are separate from the SMC keys above.

## Fan placement and USB ports

The base 14-inch M5 MacBook Pro has a [single-fan reference](https://support.apple.com/en-us/123173) and a [bottom-cover photograph](https://www.notebookcheck.net/fileadmin/_processed_/9/5/csm_macbook_pro_14_m5_case_13_39716d02cd.jpg). Fan placement requires a matching layout, a reported count of one and a speed for channel zero.

`directUSB2Socket` matches three direct USB 2 routes tested on Mac17,2 with macOS 27.2.1. The right socket reported port 4 and ordinal 3. The caller must verify the host controller, port type and direct connection. Hub routes, bandwidth and power draw are outside this catalog.

## Contributing and license

Run `swift test` offline. See [contributing](CONTRIBUTING.md) for evidence requirements and how to regenerate these tables. Distributed under [MIT](LICENSE). Include the [FixStat license](FixStat-LICENSE.txt) as described in [third-party notices](THIRD_PARTY_NOTICES.md).
