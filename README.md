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

A five-second snapshot helps identify unmapped keys on your Mac. On the [base M5 MacBook Pro](CATALOG.md#mac17-2-apple-m5), controlled tests verified 8 CPU keys and 23 GPU keys.

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="Docs/SensorReport.png">
  <source media="(prefers-color-scheme: dark)" srcset="Docs/SensorReport-dark.gif">
  <img src="Docs/SensorReport-light.gif" width="660" alt="SensorReport runs a five-second scan on an M5 MacBook, finds 143 readable keys and saves the report locally.">
</picture>

[View the completed scan](Docs/SensorReport.png)

[Request coverage](https://github.com/formnil/formnilkit/issues/new?template=hardware.yml) with just your Mac details, or [run SensorReport](CONTRIBUTING.md#collect-sensor-readings) and [share the results](https://github.com/formnil/formnilkit/issues/new?template=sensor.yml).

[Run the experimental power test](CONTRIBUTING.md#investigate-power-readings) to help investigate [unverified power rails](Research/README.md) separately from the temperature catalog.

[MIT license](LICENSE) · [Third-party notices](THIRD_PARTY_NOTICES.md) · [FixStat license](FixStat-LICENSE.txt)
