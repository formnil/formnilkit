# Battery, storage and Wi-Fi on the base M5

Mac17,2 · Apple M5 · macOS 27.2.1 · 15–16 December 2026

The read-only probe sampled controller keys and named macOS HID temperature services about twice per second. The comparison retained separate service instances by decoding their LocationID values. These findings apply to one machine and do not establish physical placement or apply to other configurations.

## Battery

macOS exposed six services named `gas gauge battery`. We compared TB1T and TB2T with each of the six. The controller sometimes updated after the HID service. For each key, we required agreement within 0.01 °C with the current or either of the two previous HID values, a lookback of roughly one second. This tolerance and window were selected on the initial trace. The unplugged trace started during the last minute of that recording.

In the initial 596 samples, TB1T and TB2T differed in 322 samples. TB1T matched TG1B in 594 of 594 complete windows and TB2T matched TG2B in 594 of 594. Swapping those gauges produced only 282 and 305 matches respectively. Without the timing allowance, the corresponding gauges matched in 528 and 568 of 596 samples.

For a separate check we excluded the overlap and used the next 149 samples covering both downloads on battery power. The two keys differed in 145 samples. Both pairs matched in all 147 complete windows, with just 6 and 9 matches after swapping. TB1T ranged from 28.3 to 28.6 °C and TB2T from 28.5 to 28.8 °C. This verifies the battery association for this configuration. The gauges and controller readings may share a source. They do not establish cell positions or additional physical sensors.

## Storage

Each trial read 21,600 MiB from a temporary 256 MiB file over 12 seconds. The first two uncached trials raised the macOS NAND channel by 8 and 6 °C and TH0x by 1.50 and 1.15 °C. An exploratory attempt to toggle caching on an already cached file was inconclusive. We repeated the experiment with separate files, setting cache policy before writing and checking the block driver's read counter. The counter includes unrelated system activity.

| Trial | Disk reads (MiB) | NAND CH0 temp | TH0x |
|---|---:|---:|---:|
| Uncached | 21,635 | +11 °C | +2.25 °C |
| Cached | 55 | −3 °C | +0.35 °C |
| Uncached | 21,636 | +9 °C | +1.36 °C |

Deltas use the maximum during the trial and five subsequent seconds minus the preceding four-second median. The machine was cooling during the cached trial. The named NAND service came from AppleEmbeddedNVMeTemperatureSensor with ID TN0n. TH0x tracked the higher of TH0A and TH0B within 0.01 °C in 590 of 596 samples. The association is documented only. Silicon uses the macOS NAND reading for verified storage temperature.

## Wi-Fi

Two download-only trials received 90 MB each over en0 in 7.4 and 7.7 seconds, separated by 24 seconds. The interface received about 97 MB per trial including overhead and background traffic. TW0P rose 1.54 °C and 0.17 °C using the same four-second baseline and five-second tail. CPU probe Tp00 changed +4.85 °C and −0.82 °C. The first trial coincided with broad warming, and the second did not reproduce the response. No named Wi-Fi temperature reference was found. Two subsequent sustained downloads changed TW0P by −0.19 °C and −0.16 °C.

### Local uploads

On 16 December 2026, the Mac sent two 400 MB streams of generated data to a browser on the local network with 65 seconds between transfers. TW0P showed the largest temperature rise among all 143 sampled controller channels during each transfer. It exceeded the next largest rise by 2.07 °C and 0.85 °C respectively.

| Trial | Duration | TX | TW0P before | Loaded | Recovery | Rise | Board change | Relative rise | Relative fall |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 50.0 s | 8.34 MB/s | 33.13 | 35.74 | 33.32 | +2.61 | +0.08 | +2.53 | +1.87 |
| 2 | 50.0 s | 8.30 MB/s | 33.22 | 36.04 | 34.10 | +2.82 | +1.12 | +1.70 | +1.30 |

Temperatures and differences are in °C. TX includes all outgoing traffic on en0. We used medians over the 15 seconds before each transfer, the final 15 seconds of each transfer and seconds 40–55 after it ended. Board change is the median change across 25 comparison channels (TPD0–TPDF and TRD0–TRD8). Relative rise and fall subtract the corresponding board movement.

Both uploads passed the predefined criteria of a rise ≥1.5 °C, relative rise ≥1 °C and relative fall ≥0.5 °C. Earlier short CPU and GPU trials did not reproduce the rise. The evidence supports a **documented Wi-Fi association** for TW0P on Mac17,2 with Apple M5 only. It cannot distinguish the radio from nearby circuitry or establish physical placement. This reading is excluded from verified peaks and alerts.
