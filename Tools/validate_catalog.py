"""Validate the published JSON independently of Swift. Requires jsonschema."""
from copy import deepcopy
import json
from pathlib import Path

from jsonschema import Draft202012Validator

root = Path(__file__).resolve().parents[1]
data = root / "Data"
schema = json.loads((data / "sensors.schema.json").read_text(encoding="utf-8"))
catalog = json.loads((data / "sensors.json").read_text(encoding="utf-8"))
Draft202012Validator.check_schema(schema)
validator = Draft202012Validator(schema)
validator.validate(catalog)

pairs = set()
for machine in catalog["machines"]:
    pair = (machine["model"], machine["processor"])
    if pair in pairs:
        raise ValueError(f"Duplicate configuration {pair}")
    pairs.add(pair)

for source in catalog["sources"].values():
    path = source["reference"].split("#", 1)[0]
    if not path.startswith("https://") and not (root / path).is_file():
        raise ValueError(f"Missing evidence file {path}")


def reject(changed, reason):
    if validator.is_valid(changed):
        raise ValueError(f"Schema accepted {reason}")


reject({**catalog, "schemaVersion": 2}, "an unsupported version")
reject({**catalog, "sources": {}}, "a missing registry")
for field, value in (("component", "invalid"), ("source", "missing"), ("evidence", "verified")):
    changed = deepcopy(catalog)
    sensor = next(s for m in changed["machines"] for s in m["sensors"].values()
                  if s["evidence"] == "documented")
    sensor[field] = value
    reject(changed, f"invalid {field}")

count = sum(len(m["sensors"]) for m in catalog["machines"])
print(f"Validated {count} assignments across {len(pairs)} configurations")
