# Sensor mappings in JSON

Download [sensors.json](sensors.json) and [sensors.schema.json](sensors.schema.json) from the same revision. The catalog contains SMC temperature key assignments. It excludes live readings, raw recordings, HID names, fan layouts and USB routes.

## Look up a key

Run this Python example in the folder containing `sensors.json`. It uses the standard library.

```python
import json
from pathlib import Path

catalog = json.loads(Path("sensors.json").read_text(encoding="utf-8"))
if catalog["schemaVersion"] != 1:
    raise ValueError("Unsupported sensor catalog")

def lookup(model, processor, key):
    for machine in catalog["machines"]:
        if (machine["model"], machine["processor"]) == (model, processor):
            return machine["sensors"].get(key)
    return None

reading = lookup("Mac14,2", "Apple M2", "TH0x")
if reading:
    source = catalog["sources"][reading["source"]]
    print(reading["component"], reading["evidence"], source["title"])
```

Output for this MacBook Air is `storage verified FixStat load test`. The same key on the M2 MacBook Pro (`Mac14,7`) has documented evidence.

## Format version 1

- Match both `model` and `processor` exactly. Each pair appears once. Look up the four-character key with its original capitalization. Treat a missing pair or key as unknown.
- `component` is a machine-readable group such as `cpu`, `battery` or `wifi`. A key does not establish the physical position of a probe or its core number.
- `evidence` is `verified` or `documented`. Use verified keys for peaks and alerts. See [evidence and limitations](../CATALOG.md#evidence).
- `source` indexes the top-level `sources` object. Each entry has a title and a reference. Resolve repository-relative paths from the root of the same FormnilKit revision. FixStat references pin the upstream data revision.
- `licenses` contains the complete FormnilKit and FixStat MIT notices. Preserve both when redistributing the data. See [third-party notices](../THIRD_PARTY_NOTICES.md).

The [Draft 2020-12 schema](sensors.schema.json) describes this snapshot. The format version is independent of the Swift package version. New assignments and source IDs can appear within version 1. Use the matching schema for each snapshot. The [validation script](../Tools/validate_catalog.py) also checks that model and processor pairs are unique.

Regenerate both files from Swift using [the contribution instructions](../CONTRIBUTING.md#submit-a-pull-request).
