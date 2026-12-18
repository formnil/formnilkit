# <img src="logo.svg" width="36" height="36" align="absmiddle" alt=""> FormnilKit

FormnilKit maps Mac temperature sensor keys to components in Swift. Your app reads the sensors. FormnilKit matches the exact Mac model and processor and tells you how well each mapping is supported.

[Browse mappings by Mac](CATALOG.md) · [JSON and schema](Data/README.md) · [Contribute readings](CONTRIBUTING.md#collect-sensor-readings)

## Install

Swift 6 · macOS 14+ · No external dependencies

In Xcode, add `https://github.com/formnil/formnilkit.git` as a package dependency and select **FormnilKit**. For Swift Package Manager, add these entries to `Package.swift`.

```swift
// Package dependencies
.package(url: "https://github.com/formnil/formnilkit.git", exact: "0.2.0")

// Target dependencies
.product(name: "FormnilKit", package: "formnilkit")
```

## Look up a sensor

The same storage key has different evidence on two M2 MacBooks. You can run this example on any Mac.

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

Coverage is partial and currently limited to MacBooks. Unknown keys return `nil` for the component. [Find verified CPU keys on your Mac](CATALOG.md#find-verified-cpu-keys-on-this-mac).

## Contribute

[Download SensorReport.swift](https://raw.githubusercontent.com/formnil/formnilkit/main/Tools/SensorReport.swift) and open the menu in Terminal with Swift 6.

```sh
cd ~/Downloads
swift SensorReport.swift
```

Choose **Quick snapshot** for a five-second scan, or use the arrow keys to explore the tests. Press Return to start. Nothing is uploaded.

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="Docs/SensorReport.png">
  <source media="(prefers-color-scheme: dark)" srcset="Docs/SensorReport-dark.gif">
  <img src="Docs/SensorReport-light.gif" width="660" alt="SensorReport shows five menu choices, switches output options and saves a five-second snapshot with 143 readable keys on an M5 MacBook.">
</picture>

[View the completed scan](Docs/SensorReport.png) · [Menu controls and direct commands](CONTRIBUTING.md#collect-sensor-readings)

[Request coverage](https://github.com/formnil/formnilkit/issues/new?template=hardware.yml) with just your Mac details, or [run SensorReport](CONTRIBUTING.md#collect-sensor-readings) and [share the results](https://github.com/formnil/formnilkit/issues/new?template=sensor.yml).

[Run the experimental power test](CONTRIBUTING.md#investigate-power-readings) to help investigate [unverified power rails](Research/README.md) separately from the temperature catalog.

[MIT license](LICENSE) · [Third-party notices](THIRD_PARTY_NOTICES.md) · [FixStat license](FixStat-LICENSE.txt)
