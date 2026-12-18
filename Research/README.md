# Research backlog

**Unverified hypotheses only.** These notes have no catalog evidence rating. They do not ship as Swift mappings or appear in the [temperature catalog](../CATALOG.md) or [JSON export](../Data/README.md). Do not use them to assign component names or add watts to a system total.

## MacBook Pro 14-inch · Mac17,2 · Apple M5

One Mac running macOS 27.2.1, tested 18 December 2026. All items below are open. The results describe this configuration only. SMC keys are case-sensitive.

### Are PMVR and PMVC opposite sides of one converter?

The difference was repeatable across power sources. Each row groups readings by the reported `PMVC` power. Values are mean `PMVR − PMVC` in watts, with sample counts in parentheses.

| PMVC band | On AC | On battery |
| --- | ---: | ---: |
| 5–8 W | 0.450 (52) | 0.445 (17) |
| 14–18 W | 0.936 (6) | 0.928 (13) |
| 19–23 W | 1.206 (5) | 1.172 (15) |

`PMVR` tracked `IMVR × VP0R`. The median absolute difference between `PMVC` and `IMVC × 3.8 V` was at most 2 µW on either supply. A fixed voltage factor can hide changes in actual output voltage. The power difference alone cannot establish conversion loss.

**Evidence needed** — Identify the physical sense points and any intervening loads on this board. Compare synchronized input and output voltage and current measurements with the counters under several loads. Recomputing power from the same counters is insufficient.

### Why does PPBR read about 2 W on AC?

| Source | Updates | Mean PPBR | Mean IPBR | Mean system power (PSTR) |
| --- | ---: | ---: | ---: | ---: |
| AC, no charging | 73 | 1.94 W | 0.149 A | 11.40 W |
| Battery | 66 | 16.99 W | 1.330 A | 16.17 W |
| AC restored | 21 | 1.93 W | 0.148 A | 10.60 W |

`PPBR` tracked `IPBR × VP0R` within 0.01 W median absolute error in each window. [Historical VirtualSMC notes](https://github.com/acidanthera/VirtualSMC/blob/master/Docs/SMCSensorKeys.txt) associate the key with battery discharge. On this Mac the battery gauge reported zero current on AC while `PPBR` stayed positive. The gauge updated more slowly than the SMC readings.

**Evidence needed** — Compare sustained discharge, active charging and AC with charging paused against a separately calibrated battery current measurement. Identify the current sensor and its zero point. Neither a fixed 2 W correction nor a separate 2 W consumer is justified.

### Which loads share the remaining rails?

| Candidate | Observation | Open test |
| --- | --- | --- |
| `PP0b` | Reached 6.60 and 6.69 W during CPU work. | Vary CPU and memory traffic separately and identify which domains the rail supplies. |
| `PP1b` | Reached 15.07 and 15.14 W during GPU compute. Modeled GPU power was 16.42 and 16.33 W. | Separate GPU and shared memory loads. Establish overlap with the chip estimate before combining readings. |
| `PO5R` | Rose 0.020–0.033 W with white screen content but about 0.22 W during GPU compute at stable backlight power. | Isolate display electronics from GPU and peripheral activity. Check the physical supply path. |

### Method and contributions

The source-switch test used six-second CPU and memory workloads with baseline intervals. The analysis excluded source transitions and collapsed consecutive identical `PMVR` readings. The conversion comparison also excluded samples where `PMVC` differed from `IMVC × 3.8 V` by more than 1 mW to reduce mismatched reads. Separate runs compared GPU compute with baseline and alternated a black and white window at unchanged brightness settings.

To contribute a report, [run SensorReport with `--power`](../CONTRIBUTING.md#investigate-power-readings). The tool compares workloads on one power source per run. Its sampling and load schedule differ from the original experiments above.

Alternatively, propose a documentation change here with the exact model, processor, macOS build or version, power source, workload, sampling interval, units and de-identified aggregate results. Include counterexamples and cite any shareable board references. Keep raw device logs, serial numbers and restricted schematics out of the repository.

Keep new hypotheses in this directory. Any future power mapping needs a separate review of its physical meaning, units, model scope and overlap with other readings. The current temperature lookup API does not cover power rails.
