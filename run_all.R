# Regenerate the simulated nights and render the HTML report.
# Run from the repository root: Rscript run_all.R

source("data-raw/simulate_nights.R")
unlink("data/reports", recursive = TRUE)
simulate_reports()

rmarkdown::render("analysis/report.Rmd", output_file = "index.html",
                  output_dir = "docs", knit_root_dir = getwd(), quiet = TRUE)
message("Report written to docs/index.html")
