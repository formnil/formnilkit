# M5 efficiency cluster follow-up

Mac17,2 · Apple M5 · macOS 27.2.1 · 15 December 2026

The device tree reported logical CPUs 0–5 in cluster E and 6–9 in cluster P. Hardware performance levels reported six Efficiency and four Super cores. System-wide active fractions below use per-CPU Mach tick deltas, excluding idle ticks. The scheduler chose the cores. No affinity or fan settings were changed.

## Cluster comparison

Each trial followed 12 s without an induced workload. Six background workers ran for 12 s on E trials. Three user-initiated workers ran for 6 s on P trials. Each worker used four independent SIMD4<Float> recurrences. Values are medians of the final nine samples under load minus the corresponding baseline medians, sampled every 300 ms. Different power and duration make raw E/P differences insufficient to identify a sensor.

| Trial | E active | P active | GPU usage |
|---|---:|---:|---:|
| E 1 | 100.0% | 1.4% | 18.4% |
| P 2 | 8.8% | 76.7% | 16.1% |
| P 3 | 8.8% | 76.4% | 15.4% |
| E 4 | 100.0% | 0.8% | 18.9% |

| Key | E first | P first | P second | E second |
|---|---:|---:|---:|---:|
| Te04 | 1.55 | 4.56 | 4.03 | 0.27 |
| Te08 | 1.58 | 4.08 | 3.67 | 0.36 |
| Te0C | 1.42 | 3.19 | 2.53 | 0.31 |
| Te0R | 0.52 | 3.03 | 2.67 | -0.58 |
| Tp0p | 0.06 | 8.61 | 8.72 | -1.19 |
| Tp0u | 0.33 | 7.33 | 6.95 | -1.17 |
| Tp0y | 0.06 | 8.75 | 8.62 | -1.17 |
| Tp12 | 0.28 | 8.52 | 8.17 | -1.44 |
| Tp16 | 0.11 | 7.64 | 6.91 | -1.70 |
| Tp1E | 0.05 | 7.17 | 7.19 | -0.77 |

## Six short efficiency pulses

Each pulse used five seconds of rest, five seconds with six background workers and five seconds of rest. To reduce cooling drift, subtract the average of the pre- and post-load medians from the loaded median. Each median uses the last seven samples of its phase. The comparison signal is the median change across eight previously verified CPU keys and eight GPU keys.

For a usable pulse every E core must exceed 90% active, mean P activity must stay below 15% during load, and mean E activity in each rest must stay below 40%. Flag a response when the key rises by at least 1 °C and exceeds the comparison signal by at least 0.8 °C. These criteria were set before running the pulses. They screen for reproducibility, without changing the original catalog verification criteria.

| Pulse | E before | E loaded | E after | P loaded | Comparison °C | Usable |
|---|---:|---:|---:|---:|---:|---|
| 1 | 12.3% | 100.0% | 13.3% | 2.0% | 0.16 | yes |
| 2 | 14.3% | 100.0% | 12.9% | 1.3% | 0.07 | yes |
| 3 | 11.1% | 100.0% | 12.7% | 0.2% | 0.12 | yes |
| 4 | 11.4% | 100.0% | 11.5% | 5.4% | 0.64 | yes |
| 5 | 11.3% | 100.0% | 14.7% | 0.3% | 0.05 | yes |
| 6 | 11.7% | 100.0% | 8.8% | 5.5% | 1.02 | yes |

| Key | 1 | 2 | 3 | 4 | 5 | 6 | Flagged |
|---|---:|---:|---:|---:|---:|---:|---:|
| Te04 | 1.47 | 1.35 | 1.35 | 2.27 | 1.27 | 2.62 | 6 |
| Te08 | 1.23 | 1.15 | 1.23 | 2.09 | 1.34 | 2.55 | 6 |
| Te0C | 1.27 | 1.12 | 1.38 | 1.95 | 1.17 | 2.40 | 6 |
| Te0R | 0.33 | 0.30 | 0.38 | 0.90 | 0.21 | 1.04 | 0 |
| Tp0p | 0.16 | 0.29 | 0.23 | 0.80 | 0.00 | 0.93 | 0 |
| Tp0u | -0.02 | 0.20 | 0.20 | 0.61 | 0.09 | 0.93 | 0 |
| Tp0y | 0.12 | 0.21 | 0.23 | 0.76 | 0.05 | 1.05 | 0 |
| Tp12 | 0.36 | 0.04 | 0.21 | 0.75 | -0.03 | 1.01 | 0 |
| Tp16 | -0.08 | 0.16 | 0.00 | 0.19 | 0.14 | 1.14 | 0 |
| Tp1E | 0.03 | 0.29 | 0.13 | 0.45 | 0.03 | 0.84 | 0 |

Comparison keys include Tp00, Tp04, Tp0C, Tp0G, Tp0O, Tp0R, Tp0X, Tp0a, Tg04, Tg0C, Tg0G, Tg0K, Tg0O, Tg0R, Tg0U, Tg0X. All temperature differences are in °C. Measurements are from one computer with normal desktop activity. No third-party mapping was loaded by the probe.

## Findings

Only Te04, Te08 and Te0C passed the pulse screen six times. Across all 143 sampled channels, every other channel passed at most once. The three median rises were 1.41, 1.29 and 1.32 °C respectively. All also responded to performance-heavy workloads. This supports an association with efficiency activity without identifying dedicated physical sensors. Te0R and the six remaining Tp candidates passed zero times. The six Tp candidates heated under performance-heavy work and also under the previous GPU workload.

FormnilKit lists Te04, Te08 and Te0C as documented efficiency-associated probes. The other seven remain unassigned. All ten stay outside verified status and temperature peaks. The signal for the three candidates was reproducible but below the original catalog threshold. The maximum reading across the ten trials was 65.58 °C.
