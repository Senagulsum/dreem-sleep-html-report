# dreem-sleep-html-report

R / R Markdown pipeline that turns locally exported **Dreem-style headband sleep reports** (30-s hypnograms, signal quality, device summary) into a reproducible HTML sleep report.

**[View the rendered HTML report](https://Senagulsum.github.io/dreem-sleep-html-report/)** · [source](analysis/report.Rmd)

> **Data notice:** all nights are **simulated** by [`data-raw/simulate_nights.R`](data-raw/simulate_nights.R). No real headband recordings are included. This project is independent and not affiliated with the maker of the Dreem headband.

## Input format

One folder per night:

```
data/reports/report-<date>-<id>/
├── sleep_stages.csv     epoch_index, device_stage_code, device_stage_label,
│                        start_unix_seconds, end_unix_seconds, epoch_duration_seconds
├── signal_quality.csv   sample_index, reported_quality
└── summary.csv          metric, value, unit, source   (device-reported numbers)
```

## What the report contains

| Section | Code |
|---|---|
| Import of every night folder | `read_all_reports()` |
| Hypnograms for all nights | `ggplot2` step plot |
| Night metrics: TIB, TST, sleep efficiency, SOL, WASO, REM latency, awakenings (≥ 1 min), stage minutes and % | `night_metrics()` |
| Distribution of N3 and REM across thirds of the night | report |
| Stage-transition probability matrix | `transition_table()` |
| Recomputed metrics vs the device's own summary, with differences flagged | `device_agreement()` |

The simulator is a time-varying Markov chain: N3 is more likely early in the night and REM late, REM is blocked for about the first hour after sleep onset, and sleep-onset latency is drawn per night. This gives hypnograms with a realistic shape for testing the pipeline.

## Reproduce

```r
install.packages(c("dplyr", "tidyr", "purrr", "readr", "ggplot2", "rmarkdown", "knitr"))
```

```bash
Rscript run_all.R
```

Tested with R 4.6.1.

## Related

- [mam-sensor-dreem-html](https://github.com/Senagulsum/mam-sensor-dreem-html): MaM Sense EMG report recorded alongside the headband, with a tab that links here

## Repository layout

```
R/            core functions only (hypnogram_metrics.R), no data generation
data-raw/     simulate_nights.R: script that generates the synthetic inputs
data/         generated inputs (reports/<one folder per night>/); replace with your own files in the same format
analysis/     report.Rmd: the analysis, reading only from data/
docs/         index.html: rendered report, served by GitHub Pages
run_all.R     regenerates data/ and renders docs/index.html
```

To run the pipeline on real data, keep `R/` and `analysis/`, skip `data-raw/`, and place your files in `data/`.

## License

MIT, see [LICENSE](LICENSE).
