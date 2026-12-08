library(tidyverse)

raw_url  <- "https://www.eia.gov/state/seds/sep_use/total/csv/use_all_phy.csv"
raw_file <- "data/raw/use_all_phy.csv"
out_file <- "data/clean/gas_per_person_2000_2024.csv"

dir.create("data/raw",   recursive = TRUE, showWarnings = FALSE)
dir.create("data/clean", recursive = TRUE, showWarnings = FALSE)
if (!file.exists(raw_file)) download.file(raw_url, raw_file, mode = "wb")

raw <- read_csv(raw_file, show_col_types = FALSE)

gas <- raw |>
  filter(MSN %in% c("MGACP", "TPOPP"),
         !State %in% c("US", "DC")) |>
  select(State, MSN, `2000`:`2024`) |>
  pivot_longer(`2000`:`2024`, names_to = "year", values_to = "value",
               names_transform = list(year = as.integer)) |>
  pivot_wider(names_from = MSN, values_from = value) |>
  rename(state = State, gas_kbbl = MGACP, pop_k = TPOPP) |>
  mutate(
    gas_gal_pp   = gas_kbbl / pop_k * 42,
    log_gas_pp   = log(gas_gal_pp),
    year_c       = (year - 2012) / 10,
    covid2020    = as.integer(year == 2020),
    post_covid   = as.integer(year >= 2021)
  ) |>
  arrange(state, year)

stopifnot(n_distinct(gas$state) == 50,
          nrow(gas) == 50 * 25,
          !anyNA(gas))

write_csv(gas, out_file)
cat("Saved", nrow(gas), "rows to", out_file, "\n")
print(summary(select(gas, gas_gal_pp, year_c)))
