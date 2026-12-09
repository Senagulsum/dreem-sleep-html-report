# Read Dreem-style report folders and compute standard sleep metrics from the
# 30-s hypnogram (AASM-style definitions).

suppressPackageStartupMessages({
  library(dplyr)
  library(purrr)
  library(readr)
})

read_report <- function(dir) {
  night <- basename(dir)
  list(
    stages = read_csv(file.path(dir, "sleep_stages.csv"), show_col_types = FALSE) |>
      mutate(night = night,
             time = as.POSIXct(start_unix_seconds, origin = "1970-01-01", tz = "UTC"),
             stage = factor(device_stage_label, c("WAKE", "REM", "N1", "N2", "N3"))),
    quality = read_csv(file.path(dir, "signal_quality.csv"), show_col_types = FALSE) |>
      mutate(night = night),
    summary = read_csv(file.path(dir, "summary.csv"), show_col_types = FALSE,
                       col_types = cols(.default = col_character())) |>
      mutate(night = night)
  )
}

read_all_reports <- function(root = "data/reports") {
  dirs <- list.dirs(root, recursive = FALSE)
  reps <- map(dirs, read_report)
  list(stages = map_dfr(reps, "stages"),
       quality = map_dfr(reps, "quality"),
       summary = map_dfr(reps, "summary"))
}

# Count wake bouts after sleep onset lasting at least `min_epochs` epochs
count_awakenings <- function(is_wake, min_epochs = 2) {
  r <- rle(is_wake)
  sum(r$values & r$lengths >= min_epochs)
}

night_metrics <- function(stages, epoch_min = 0.5) {
  stages |>
    arrange(night, epoch_index) |>
    group_by(night) |>
    summarise(
      lights_off = min(time),
      tib_min = n() * epoch_min,
      onset_epoch = which(stage != "WAKE")[1],
      final_wake_epoch = max(which(stage != "WAKE")),
      tst_min = sum(stage != "WAKE") * epoch_min,
      sol_min = (onset_epoch - 1) * epoch_min,
      waso_min = sum(stage[onset_epoch:final_wake_epoch] == "WAKE") * epoch_min,
      rem_latency_min = (which(stage == "REM")[1] - onset_epoch) * epoch_min,
      awakenings = count_awakenings(stage[onset_epoch:final_wake_epoch] == "WAKE"),
      n1_min = sum(stage == "N1") * epoch_min,
      n2_min = sum(stage == "N2") * epoch_min,
      n3_min = sum(stage == "N3") * epoch_min,
      rem_min = sum(stage == "REM") * epoch_min,
      .groups = "drop"
    ) |>
    mutate(sleep_efficiency = 100 * tst_min / tib_min,
           across(c(n1_min, n2_min, n3_min, rem_min),
                  ~ 100 * .x / tst_min, .names = "{sub('_min', '_pct', .col)}")) |>
    select(-onset_epoch, -final_wake_epoch)
}

# Stage-to-stage transition probabilities (row = from, column = to)
transition_table <- function(stages) {
  stages |>
    arrange(night, epoch_index) |>
    group_by(night) |>
    mutate(next_stage = lead(stage)) |>
    ungroup() |>
    filter(!is.na(next_stage)) |>
    count(stage, next_stage) |>
    group_by(stage) |>
    mutate(prob = n / sum(n)) |>
    ungroup()
}

# Compare recomputed metrics with what the device reported
device_agreement <- function(metrics, summary) {
  dev <- summary |>
    filter(metric %in% c("total_sleep_time", "sleep_onset_latency", "sleep_efficiency")) |>
    mutate(value = as.numeric(value)) |>
    select(night, metric, device = value)
  ours <- metrics |>
    transmute(night, total_sleep_time = tst_min, sleep_onset_latency = sol_min,
              sleep_efficiency) |>
    tidyr::pivot_longer(-night, names_to = "metric", values_to = "recomputed")
  inner_join(dev, ours, by = c("night", "metric")) |>
    mutate(difference = recomputed - device)
}
