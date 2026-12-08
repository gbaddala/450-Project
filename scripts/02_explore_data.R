library(tidyverse)

dir.create("figures", showWarnings = FALSE)
dir.create("output",  showWarnings = FALSE)

gas <- read_csv("data/clean/gas_per_person_2000_2024.csv", show_col_types = FALSE)
raw <- read_csv("data/raw/use_all_phy.csv", show_col_types = FALSE)

theme_set(theme_minimal(base_size = 14))

us_long <- raw |>
  filter(State == "US", MSN %in% c("MGACP", "TPOPP")) |>
  select(MSN, `1960`:`2024`) |>
  pivot_longer(-MSN, names_to = "year", values_to = "value",
               names_transform = list(year = as.integer)) |>
  pivot_wider(names_from = MSN, values_from = value) |>
  mutate(gal_pp = MGACP / TPOPP * 42)

p_context <- ggplot(us_long, aes(year, gal_pp)) +
  annotate("rect", xmin = 2000, xmax = 2024, ymin = -Inf, ymax = Inf,
           fill = "steelblue", alpha = 0.12) +
  annotate("text", x = 2012, y = max(us_long$gal_pp) * 1.02,
           label = "Our study period", colour = "steelblue4", size = 4.5) +
  geom_line(linewidth = 1) +
  labs(title = "U.S. gasoline use per person, 1960-2024",
       x = "Year", y = "Gallons per person per year",
       caption = "Source: EIA State Energy Data System (transportation motor gasoline)")
ggsave("figures/01_us_context_1960_2024.png", p_context, width = 9, height = 5, dpi = 200)

nat_avg <- gas |> group_by(year) |> summarise(gas_gal_pp = mean(gas_gal_pp))

p_states <- ggplot(gas, aes(year, gas_gal_pp, group = state)) +
  geom_line(colour = "grey70", alpha = 0.8) +
  geom_line(data = nat_avg, aes(group = NULL), colour = "firebrick", linewidth = 1.4) +
  geom_vline(xintercept = 2020, linetype = "dashed") +
  annotate("text", x = 2020.3, y = 640, label = "COVID-19", hjust = 0) +
  labs(title = "Gasoline use per person: 50 states (grey) and average (red)",
       x = "Year", y = "Gallons per person per year")
ggsave("figures/02_states_2000_2024.png", p_states, width = 9, height = 5, dpi = 200)

p_hist <- gas |>
  select(`Gallons per person` = gas_gal_pp, `log(Gallons per person)` = log_gas_pp) |>
  pivot_longer(everything()) |>
  ggplot(aes(value)) +
  geom_histogram(bins = 35, fill = "steelblue", colour = "white") +
  facet_wrap(~name, scales = "free") +
  labs(title = "Response variable", x = NULL, y = "Count")
ggsave("figures/03_response_histogram.png", p_hist, width = 9, height = 4, dpi = 200)

summary_tbl <- gas |>
  summarise(
    states = n_distinct(state), years = n_distinct(year), observations = n(),
    mean_gal = mean(gas_gal_pp), sd_gal = sd(gas_gal_pp),
    min_gal = min(gas_gal_pp), max_gal = max(gas_gal_pp)
  ) |>
  mutate(across(where(is.double), \(x) round(x, 1)))
write_csv(summary_tbl, "output/data_summary.csv")
print(summary_tbl)

by_year <- nat_avg |> filter(year %in% c(2000, 2007, 2019, 2020, 2021, 2024)) |>
  mutate(gas_gal_pp = round(gas_gal_pp, 1))
write_csv(by_year, "output/average_by_key_year.csv")
print(by_year)
