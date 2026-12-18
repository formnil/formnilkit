# Contributing to FormnilKit

## Report a Mac without writing code

A model ID, processor string and macOS version are enough to request coverage. Desktop Macs, Intel Macs and partial results are welcome. You do not need to install anything or run a benchmark.

1. Open Terminal and run these read-only commands. They print the three values locally and send nothing.
   ```sh
   sysctl -n hw.model
   sysctl -n machdep.cpu.brand_string
   sw_vers -productVersion
   ```
2. Look for the **exact model and processor pair** in the [catalog](CATALOG.md). Search [existing hardware reports](https://github.com/formnil/formnilkit/issues?q=is%3Aissue) for the model ID. Add a comment if someone has already reported the same configuration.
3. Otherwise, [open a hardware report](https://github.com/formnil/formnilkit/issues/new?template=hardware.yml). Use a title such as `[Hardware] Mac14,2 · Apple M2 · storage key`. For a missing Mac, skip the optional measurement fields.

**Issues are public.** Copy only the values, without the Terminal prompt. Omit serial numbers, UUIDs, device IDs, account names, file paths, network addresses and other identifying details. Please leave out screenshots and full system reports.

## Collect sensor readings

[SensorReport.swift](Tools/SensorReport.swift) is an optional, standalone Terminal tool for macOS with Swift 6 installed. It discovers candidate keys directly from AppleSMC, even on Macs with no known mappings. Only **CPU & GPU** (`--auto`) and **Power rails** ([`--power`](#investigate-power-readings)) start workloads. The tool never changes settings or sends data. The Swift interpreter may use its normal build cache.

### Interactive menu

Download the [raw Swift file](https://raw.githubusercontent.com/formnil/formnilkit/main/Tools/SensorReport.swift) to Downloads. Open Terminal and run the following commands.

```sh
cd ~/Downloads
swift SensorReport.swift
```

Use ↑ and ↓ or a number to select a test. Use ← or → to switch between saving Markdown in the current directory and printing in Terminal. Press Return to start or Q to quit. The menu defaults to saving a quick snapshot. Existing files are preserved.

| Selection | Time | Direct command |
| --- | --- | --- |
| 1 · [Quick snapshot](#five-second-snapshot) | 5 sec | `swift SensorReport.swift --snapshot` |
| 2 · [CPU & GPU](#automatic-cpu-and-gpu-test) | 92 sec | `swift SensorReport.swift --auto` |
| 3 · [Power rails](#investigate-power-readings) | 124 sec | `swift SensorReport.swift --power` |
| 4 · [Guided comparison](#guided-comparison) | 40 sec | `swift SensorReport.swift --compare` |
| 5 · [Replay a recording](#record-and-replay) | Offline | `swift SensorReport.swift --replay FormnilKit-recording.json` |

On **CPU & GPU**, press R to opt into [recording](#record-and-replay). Moving to another test turns recording off. For replay, enter a local JSON path or press Return to use `FormnilKit-recording.json` in the current folder.

Small terminals, VoiceOver and Reduce Motion use numbered prompts. Use `--menu --plain` for the same prompts without styling. With redirected input or output, or in CI, no arguments still runs a passive snapshot. Direct commands skip the menu and print Markdown unless you add `--save`. Use `--help` for all flags.

### Automatic CPU and GPU test

1. Open [the source file](Tools/SensorReport.swift) and choose **Download raw file** in GitHub. Save it as `SensorReport.swift` in Downloads. You can review the entire program before running it.
2. Open Terminal and run the following commands. If you don't have the Swift tools installed, the [basic hardware report](#report-a-mac-without-writing-code) is still helpful.
   ```sh
   cd ~/Downloads
   swift SensorReport.swift --auto --save
   ```
3. Leave the Mac awake and idle for about 92 seconds. Keep the same power source. The CPU and GPU will be busy briefly. No clicking, switching apps or timing is needed. Press Control-C to cancel.
4. Read the automatic summary in Terminal. Open `FormnilKit-automatic.md` in Downloads with TextEdit to see the same summary and each key’s measurements. [Review and share](#review-and-share) the report if you choose.

The tool runs CPU, GPU, GPU and CPU trials in that order. Each trial has six seconds of work after a fresh idle baseline. The first three baselines last 12 seconds each. The fourth lasts 22 seconds to allow extra cooling after GPU work. A final ten seconds records recovery. CPU trials use up to three workers in 60 ms bursts separated by 40 ms of rest to limit shared heating. GPU trials submit continuous compute batches to the default Metal device. The report gives completed Metal batch counts, not GPU utilization. Each temperature is the median of the last six samples in a phase at two samples per second. A dash means fewer than three valid samples.

If macOS thermal pressure rises above nominal, a readable candidate reaches 90 °C, the power source changes or sampling is interrupted, the test stops without saving a partial run. The cutoff is a test precaution. If the Mac cannot run the Metal workload or the test stops, use the passive snapshot below.

### Reading the automatic summary

SensorReport compares each workload with its immediately preceding baseline using the unrounded phase medians. Both rises must reach 6 °C. The weaker rise must beat the other workload’s strongest rise by at least 2 °C and at least 40%. Both workloads use the same rule.

It then checks the full traces, including idle and recovery. The scorer receives only temperatures. It does not use model identifiers, sensor names, catalog entries or expected counts. These are experimental screening rules developed using one M5 MacBook Pro. Other machines may have isolated sensors or coarser measurements.

| Result | Meaning |
| --- | --- |
| CPU-responsive or GPU-responsive | The key passed the workload comparison, strength and peer checks. |
| Secondary response | The workload comparison passed but the response was weaker or lacked a distinct peer. |
| Possible alias | The workload comparison passed but the value exactly matched at least one other channel in at least 90% of its valid samples. The matching channel may vary. |
| Inconclusive | Neither workload won the comparison consistently. |
| Incomplete | A phase median was missing or a candidate had fewer than 90% of the expected samples. Keys with no usable medians are omitted. |

For each workload, the strength check requires a mean rise at least 70% of the strongest remaining candidate’s mean rise. A peer must pass the same workload and strength checks, overlap on at least 80% of the sample times and differ by no more than 0.8 °C on average in absolute terms. Possible aliases do not count as peers.

The Markdown report includes the decisions and rounded phase medians. By default, full traces are discarded after scoring, so the report alone cannot reproduce all checks. Shared heating can still produce a match. Isolated or duplicated readings can be real sensors. The collector never changes the catalog or its evidence levels.

### Record and replay

To let someone else test a scoring change without running another workload, opt in before starting the automatic test. From the directory containing the downloaded script, run the following command.

```sh
swift SensorReport.swift --auto --record --save
```

This creates `FormnilKit-recording.json` and `FormnilKit-automatic.md`. The recording is optional. Ordinary `--auto` and `--save` never export raw traces. Move previous outputs before recording again. A cancelled or thermally interrupted trial produces no recording.

To rescore the JSON on a Mac with Swift, run the following commands. Replay does not query hardware, start Metal or run workloads.

```sh
swift SensorReport.swift --replay FormnilKit-recording.json --save
cmp FormnilKit-automatic.md FormnilKit-replay.md
```

A successful `cmp` prints nothing. Use the same script revision for an exact comparison. A newer scoring rule can change the report. Without `--save`, replay prints Markdown instead. Keep the JSON if you want to rescore later. Earlier Markdown tables lack the full traces needed for replay.

**Privacy.** Recording mode omits the Mac model, processor name and macOS version from both files. It saves no serial number, username, paths, network data, applications or wall-clock timestamps. Sensor keys and timing patterns may still suggest a hardware family. Treat the file as potentially identifying. Nothing is uploaded. Review it locally before deciding whether to share it. Posting a recording beside a public issue can link it to your account and hardware. For model comparisons, provide the model and chip separately if you choose.

**Format v1.** The JSON holds the phase durations in schedule order, sample frequency, power category, CPU worker count, Metal memory category, completed batch counts and ordered key/encoding pairs. The 184 sample rows are synchronous half-second ticks across all nine phases. Each column follows the probe order. Values are unrounded °C or `null` for an unavailable reading. Phase boundaries follow the sample counts, with no absolute clock. Replay reconstructs the final six samples of each phase and rechecks the whole time series. It reads no stored answers. Only complete v1 recordings up to 8 MiB are accepted.

### Example report

An illustrative plain-text summary from the automatic test follows.

```text
Workload responses · 9 keys
CPU-responsive (2): Tp00 Tp04
GPU-responsive (2): Tg04 Tg0C
Secondary responses: 1 · Possible aliases: 2
Inconclusive: 1 · Incomplete: 1
Workload responses alone cannot identify a sensor’s physical location.
```

Two illustrative rows in °C from a larger report. Qualifying peer rows are omitted. The saved file also includes the key encoding, model, processor, macOS, power source and workload details.

| Key | Response | Base 1 | CPU 1 | Base 2 | GPU 1 | Base 3 | GPU 2 | Base 4 | CPU 2 | Recovery |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `Tp00` | CPU-responsive | 34 | 51 | 36 | 39 | 35 | 38 | 36 | 52 | 37 |
| `Tg04` | GPU-responsive | 33 | 36 | 35 | 50 | 36 | 52 | 36 | 39 | 36 |

Compare each loaded reading with the baseline immediately to its left. In this example, `Tp00` rises by 17 and 16 °C during CPU work, but only 3 °C in each GPU trial. That makes it worth investigating. Shared heat, scheduling and background activity can affect readings. The collector never assigns a component or promotes a key to verified.

### Five-second snapshot

For a passive reading, run this in the folder containing the downloaded file.

```sh
swift SensorReport.swift --save
```

Open `FormnilKit-snapshot.md` with TextEdit. The table lists candidate keys, encoding and median temperature in °C. A snapshot helps establish which keys exist. It cannot identify the component behind each key.

For a direct snapshot in Terminal, use `--snapshot` without `--save`. The tool never replaces an existing report. Rename the previous file before repeating a run.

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

Sharing is optional. GitHub issues are public. Nothing is uploaded automatically.

1. Review the Markdown. Standard reports include your model, processor, macOS version, power source and measurements. Recording and replay omit hardware identity. Leave out shell prompts, personal details and raw JSON.
2. With `--save`, run the copy command printed by SensorReport in the same folder, for example `pbcopy < FormnilKit-automatic.md`. Without `--save`, copy only the Markdown between the two markers in Terminal. For long reports, keep the header, summary, table headings and relevant rows.
3. Open the [SensorReport issue form](https://github.com/formnil/formnilkit/issues/new?template=sensor.yml). Add a short title and paste into **SensorReport output**. For `--compare`, describe the activity under **Test context**. Preview the issue, confirm the privacy check and submit.

### Limitations

AppleSMC is undocumented. For temperature readings the tool accepts only four-character alphanumeric keys starting with uppercase T, with float or signed 8.8 encoding and readings from 1 to 125 °C. These are filters for candidate data. Some keys may represent other values, and some Macs expose different formats or only named HID sensors. If nothing is readable, report the three system values above. Never run the tool with sudo or change security settings.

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

## Investigate power readings

Help test the [power rail hypotheses](Research/README.md) even if your Mac is missing from the catalog. These results stay separate from temperature mappings. You need macOS, Swift 6, a built-in Metal device and readable SMC power and temperature keys.

1. Download the raw [SensorReport.swift](Tools/SensorReport.swift) file to Downloads. Run this command in Terminal.

   ```sh
   cd ~/Downloads
   swift SensorReport.swift --power --save
   ```

2. Leave the Mac awake and otherwise idle for about two minutes. Keep the same power source, brightness and connected devices. Control-C cancels. The tool uses the same thermal and timing safeguards as [the automatic temperature test](#automatic-cpu-and-gpu-test).
3. Review the local `FormnilKit-power-AC.md`, `FormnilKit-power-battery.md` or `FormnilKit-power-UPS.md`. [Share the Markdown](#review-and-share) in a SensorReport issue if you choose. Include any background activity or charging changes. One run is useful. For a paired comparison, let the Mac cool, change power source **between runs**, then repeat on the same Mac. Existing files are preserved.

### What the power test measures

The 124-second schedule alternates idle periods with six-second CPU, GPU, GPU, CPU, memory copy and memory copy trials. Each targets 30 ms of work per 100 ms. Copies run in memory between two 32 MiB buffers and also exercise the CPU. This test leaves the display and power settings alone. It cannot isolate display electronics.

The tool checks only `PSTR`, `PMVR`, `PMVC`, `PPBR`, `PP0b`, `PP1b`, `PO5R`, `PBLR`, `IMVR`, `IMVC`, `IPBR` and `VP0R` with four-byte float encoding. It skips unavailable channels. Temperature readings guard the test and stay out of this report. Charging status is checked at the start and end. No raw recording or replay is available for this mode.

Terminal flags wattage candidates only when both trials exceed every idle median by at least 0.1 W. This experimental filter requires all idle medians and both workload medians. A shared supply can appear under several workloads. No flag can also mean missing data.

Each pair in the report gives the first and second change from the preceding idle period. For example, `0.6000 / 0.5500` means the reading rose in both trials. Each phase uses the median of the final eight polls at 2 Hz. A dash means fewer than three usable polls. A measured zero stays zero. Repeated polls can reflect the same hardware update.

The same-poll checks compare `PMVR` and `PPBR` to their candidate current × voltage products and `PMVC` to `IMVC × 3.8`. The report also measures `PMVR − PMVC`. Keys can update at different times or have different meanings on other Macs. Agreement alone cannot establish a physical rail, conversion loss or independent wattage. Keep observations in the research backlog pending review.

## Submit a pull request

Use Swift 6 on macOS 14 or later. No sibling checkout or network access is needed for local tests.

1. For an identity, cite the model reference in [Models.swift](Sources/FormnilKit/Catalog/Models.swift). For measured mappings, add the exact configuration to [Measurements.swift](Sources/FormnilKit/Catalog/Measurements.swift) and link the supporting evidence in [Evidence.swift](Sources/FormnilKit/Catalog/Evidence.swift). Include only de-identified aggregate results, methods and limitations.
2. Test the matching configuration, a different model with the same chip and a different chip with the same model. Check evidence levels, case-sensitive keys and unknown results. Update the [coverage assertions](Tests/FormnilKitTests/CatalogTests.swift) if totals change.
3. Run the following from the repository root. Commit the regenerated Markdown, JSON and schema together. Edit the Swift sources to change mappings. CI rejects drift in any generated file.
   ```sh
   Tools/update-catalog.sh
   swift test
   git diff -- CATALOG.md Data/sensors.json Data/sensors.schema.json
   ```

4. To run the independent JSON checks locally, use an isolated Python environment. The Swift package and generator have no Python dependency.

   ```sh
   python3 -m venv local/schema-env
   local/schema-env/bin/python -m pip install jsonschema==4.25.1
   local/schema-env/bin/python Tools/validate_catalog.py
   ```

### Reproduce the FixStat import

Download the raw JSON linked in [the notices](THIRD_PARTY_NOTICES.md) outside this checkout. Run `python3 Tools/import_fixstat.py /path/to/sensor-map.json` and check `git diff --exit-code -- Sources/FormnilKit/Catalog/FixStat.swift`. The importer checks the input digest. Review evidence and licensing again before changing the pin.

Submit only material you can share under the project's MIT license or clearly identify compatible third-party sources and include their notices.
