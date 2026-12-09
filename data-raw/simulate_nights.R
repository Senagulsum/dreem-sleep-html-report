# Simulate Dreem-style headband sleep reports.
#
# Each night gets its own folder with the files a local report export holds:
#   sleep_stages.csv    one row per 30-s epoch
#   signal_quality.csv  per-sample quality score
#   summary.csv         device-reported metrics (metric, value, unit, source)
# Stage codes here are illustrative, not the device's internal coding.
# Hypnograms come from a Markov chain whose transition probabilities shift
# across the night (more N3 early, more REM late). Nothing here is a real
# recording.

suppressPackageStartupMessages({
  library(dplyr)
  library(purrr)
  library(readr)
})

stage_labels <- c("WAKE", "N1", "N2", "N3", "REM")

transition_matrix <- function(frac_night, rem_allowed = TRUE) {
  n3 <- 0.05 * (1 - frac_night)^2                         # deep sleep fades
  rem <- if (rem_allowed) 0.02 + 0.04 * frac_night else 0  # REM pressure rises
  m <- rbind(
    WAKE = c(0.80, 0.17, 0.03, 0.00, 0.00),
    N1   = c(0.05, 0.60, 0.34, 0.00, 0.01 * rem_allowed),
    N2   = c(0.012, 0.02, 0.95 - n3 - rem, n3, rem),
    N3   = c(0.008, 0.00, 0.05, 0.94, 0.00),
    REM  = c(0.02, 0.03, 0.04, 0.00, 0.91)
  )
  m / rowSums(m)
}

simulate_night <- function(night_start, hours_in_bed = 8, epoch_s = 30) {
  n <- round(hours_in_bed * 3600 / epoch_s)
  s <- integer(n)
  # Sleep-onset latency: wake epochs before the first sleep epoch
  sol_epochs <- max(2, round(rlnorm(1, log(24), 0.5)))
  s[seq_len(sol_epochs)] <- 1L
  s[sol_epochs + 1] <- 2L                     # enter N1
  for (i in (sol_epochs + 2):n) {
    # No REM in roughly the first hour after sleep onset
    p <- transition_matrix(i / n, rem_allowed = (i - sol_epochs) > 120)[s[i - 1], ]
    s[i] <- sample(5, 1, prob = p)
  }
  start <- as.numeric(night_start) + (seq_len(n) - 1) * epoch_s
  tibble(epoch_index = seq_len(n) - 1,
         device_stage_code = s - 1L,
         device_stage_label = stage_labels[s],
         start_unix_seconds = start,
         end_unix_seconds = start + epoch_s,
         epoch_duration_seconds = epoch_s)
}

device_summary <- function(stages) {
  slept <- stages$device_stage_label != "WAKE"
  onset <- which(slept)[1]
  tst <- sum(slept) * 0.5
  # The device's own numbers are rounded and computed its own way; the report
  # recomputes them and checks agreement.
  tibble::tribble(
    ~metric,                 ~value,                               ~unit,      ~source,
    "report_format",         "simulated",                          "",         "schema",
    "record_start_unix_seconds", as.character(min(stages$start_unix_seconds)), "Unix seconds", "device",
    "total_sleep_time",      as.character(round(tst + rnorm(1, 0, 3))), "minutes", "device",
    "sleep_onset_latency",   as.character((onset - 1) * 0.5),      "minutes",  "device",
    "sleep_efficiency",      as.character(round(100 * tst / (nrow(stages) * 0.5))), "percent", "device"
  )
}

simulate_reports <- function(n_nights = 6, out_dir = "data/reports", seed = 42) {
  set.seed(seed)
  first <- as.POSIXct("2025-04-07 23:00:00", tz = "UTC")
  walk(seq_len(n_nights), \(k) {
    start <- first + (k - 1) * 86400 + round(rnorm(1, 0, 1800))
    st <- simulate_night(start, hours_in_bed = runif(1, 7, 8.75))
    dir <- file.path(out_dir, sprintf("report-%s-sim%02d",
                                      format(start, "%Y%m%d-%H%M%S"), k))
    dir.create(dir, recursive = TRUE, showWarnings = FALSE)
    write_csv(st, file.path(dir, "sleep_stages.csv"))
    write_csv(tibble(sample_index = 0:19,
                     reported_quality = round(pmin(1, rbeta(20, 8, 1.5)), 2)),
              file.path(dir, "signal_quality.csv"))
    write_csv(device_summary(st), file.path(dir, "summary.csv"))
  })
}

if (sys.nframe() == 0) {
  simulate_reports()
  message("Simulated nights written to data/reports/")
}
