# Contributing to FormnilKit

## Report a Mac without writing code

A model ID, processor string and macOS version are enough to request coverage. Desktop Macs, Intel Macs and partial results are welcome. You do not need to install anything or run a benchmark.

1. Open Terminal and run these read-only commands. They print the three values locally and send nothing.
   ```sh
   sysctl -n hw.model
   sysctl -n machdep.cpu.brand_string
   sw_vers -productVersion
   ```
2. Look for the **exact model and processor pair** in the [catalog](README.md#sensor-mappings). Search [existing hardware reports](https://github.com/formnil/formnilkit/issues?q=is%3Aissue) for the model ID. Add a comment if someone has already reported the same configuration.
3. Otherwise, [open a hardware report](https://github.com/formnil/formnilkit/issues/new?template=hardware.yml). Use a title such as `[Hardware] Mac14,2 · Apple M2 · storage key`. For a missing Mac, skip the optional measurement fields.

**Issues are public.** Copy only the values, without the Terminal prompt. Omit serial numbers, UUIDs, device IDs, account names, file paths, network addresses and other identifying details. Please leave out screenshots and full system reports.

## Collect sensor readings

[SensorReport.swift](Tools/SensorReport.swift) is an optional, standalone Terminal tool for macOS with Swift 6 installed. It discovers candidate keys directly from AppleSMC, even on Macs with no known mappings. It never changes settings, starts workloads or sends data. The Swift interpreter may use its normal build cache.

### Five-second snapshot

1. Open [the source file](Tools/SensorReport.swift) and choose **Download raw file** in GitHub. Save it as `SensorReport.swift` in Downloads. You can review the entire program before running it.
2. Open Terminal and run the following commands. If you don't have the Swift tools installed, the [basic hardware report](#report-a-mac-without-writing-code) is still helpful.
   ```sh
   cd ~/Downloads
   swift SensorReport.swift --save
   ```
3. Open `FormnilKit-snapshot.md` in Downloads with TextEdit. Check the model, processor and macOS version. The table lists candidate keys, encoding and median temperature in °C. A snapshot helps establish which keys exist. It cannot identify the component behind each key.

Omit `--save` to print the report in Terminal. The tool never replaces an existing report. Rename the previous file before repeating a run. Press Control-C to cancel.

### Guided comparison

To investigate a possible association, choose **one** ordinary activity you can start and stop, such as playing a local video. Prepare it first, keep Terminal visible and keep the power source unchanged. Run this in the same folder.

```sh
swift SensorReport.swift --compare --save
```

| Prompt | Duration | What to do |
| --- | ---: | --- |
| Idle | 10 seconds | Leave the Mac idle. |
| Active | 15 seconds | Start the activity when prompted. |
| Recovery | 15 seconds | Stop it and leave the Mac idle again. |

The tool records one reading per second in the final five seconds of each phase. It saves the median of at least three valid samples or a dash if too few were available. It does not monitor apps or detect whether you followed the prompts. Describe what you did, including any delay or unrelated activity. A repeat after cooldown and a comparison with a different activity help separate possible causes.

### Review and share

Open `FormnilKit-comparison.md` or `FormnilKit-snapshot.md` locally. The report contains model, processor, macOS version, power source, phase durations and aggregate candidate readings. It excludes serial numbers, filenames, usernames and network details. Review it before posting. Paste the Markdown into the **SensorReport output** field of a [hardware report](https://github.com/formnil/formnilkit/issues/new?template=hardware.yml). Include the activity in **What did you observe?** You can share just the header and relevant rows.

### Limitations

AppleSMC is undocumented. The tool accepts only four-character alphanumeric keys starting with uppercase T, with float or signed 8.8 encoding and readings from 1 to 125 °C. These are filters for candidate data. Some keys may represent other values, and some Macs expose different formats or only named HID sensors. If nothing is readable, report the three system values above. Never run the tool with sudo or change security settings.

## Share a measurement from another tool

If your existing monitoring tool shows raw keys, include the exact key or complete HID service name and the tool version. A label like “CPU 1” alone cannot establish a mapping. Tell us what you expected and what you observed.

For example, if a reading changes during an ordinary file copy, summarize the idle, copy and recovery readings in °C, the duration of each phase, the power source and whether it happened more than once. Include any simultaneous CPU or GPU activity. A file copy can exercise multiple components. No stress tests or changes to system settings are needed.

## How reports become mappings

| Evidence | What it supports |
| --- | --- |
| Model and processor strings | A coverage request. Identity entries also need a public model reference. |
| A raw key and a reading | Evidence that the key exists. The component stays unknown. |
| A published association or repeatable response with possible confounders | A documented association for that configuration. |
| Controlled comparisons that isolate the component, repeated agreement with a named gauge, or an explicit macOS temperature service name | A verified label after review. |

Keep ambiguous readings unassigned. Never copy a map to a sibling configuration solely because the chip matches. A report can be useful even if no mapping changes.

## Submit a pull request

Use Swift 6 on macOS 14 or later. No sibling checkout or network access is needed for local tests.

1. For an identity, cite the model reference in [Models.swift](Sources/FormnilKit/Catalog/Models.swift). For measured mappings, add the exact configuration to [Measurements.swift](Sources/FormnilKit/Catalog/Measurements.swift) and link the supporting evidence in [Evidence.swift](Sources/FormnilKit/Catalog/Evidence.swift). Include only de-identified aggregate results, methods and limitations.
2. Test the matching configuration, a different model with the same chip and a different chip with the same model. Check evidence levels, case-sensitive keys and unknown results. Update the [coverage assertions](Tests/FormnilKitTests/CatalogTests.swift) if totals change.
3. Run the following from the repository root. Commit the regenerated README with the data. CI checks the tables for drift.
   ```sh
   swift test
   Tools/update-readme.sh
   git diff -- README.md
   ```

### Reproduce the FixStat import

Download the raw JSON linked in [the notices](THIRD_PARTY_NOTICES.md) outside this checkout. Run `python3 Tools/import_fixstat.py /path/to/sensor-map.json` and check `git diff --exit-code -- Sources/FormnilKit/Catalog/FixStat.swift`. The importer checks the input digest. Review evidence and licensing again before changing the pin.

Submit only material you can share under the project's MIT license or clearly identify compatible third-party sources and include their notices.
