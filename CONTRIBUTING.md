# Contributing

Run `swift test` with Swift 6 on macOS 14 or later. Include the exact model identifier, processor string, OS version, source, test method and limitations. Share only the minimum aggregate observations. Remove serial numbers, device identifiers, account names, network addresses and personal paths. Keep raw system dumps out of Git.

Add positive fixtures and negative cases for mismatched hardware. A repeatable association can support a documented label. Verification needs controlled workload contrasts, a named gauge match or a complete OS service label. Leave ambiguous keys unknown. Update the coverage table and tests together.

To reproduce the generated table, download the raw JSON linked in [the notices](THIRD_PARTY_NOTICES.md) outside this checkout. Run `python3 Tools/import_fixstat.py /path/to/sensor-map.json` and check `git diff --exit-code -- Sources/FormnilKit/Catalog/FixStat.swift`. The importer checks the input digest. Review evidence and licensing again before changing the pin.

Submit only material you can share under the project's MIT license or clearly identify compatible third-party sources and include their notices.
