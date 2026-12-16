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

## Share a measurement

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
