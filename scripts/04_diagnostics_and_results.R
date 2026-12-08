library(tidyverse)
library(brms)
library(bayesplot)
library(posterior)

theme_set(theme_minimal(base_size = 14))
color_scheme_set("blue")
dir.create("figures", showWarnings = FALSE)
dir.create("output",  showWarnings = FALSE)

gas      <- read_csv("data/clean/gas_per_person_2000_2024.csv", show_col_types = FALSE)
m_main   <- readRDS("output/fits/m_main.rds")
m_run1   <- readRDS("output/fits/m_main_run1_2000iter.rds")
m_pooled <- readRDS("output/fits/m_pooled.rds")
m_tight  <- readRDS("output/fits/m_tight.rds")
m_wide   <- readRDS("output/fits/m_wide.rds")
m_prior  <- readRDS("output/fits/m_prior_only.rds")

key_pars <- c("b_Intercept", "b_year_c", "b_covid2020", "b_post_covid",
              "sd_state__Intercept", "sd_state__year_c", "sigma")
nice <- c(b_Intercept = "alpha (national baseline)", b_year_c = "theta1 (trend per decade)",
          b_covid2020 = "theta2 (COVID 2020)", b_post_covid = "theta3 (post-COVID 2021-24)",
          sd_state__Intercept = "tau_alpha (state baseline SD)",
          sd_state__year_c = "tau_theta (state trend SD)", sigma = "sigma (noise)")
pct <- function(b) (exp(b) - 1) * 100

ggsave_ <- function(name, plot, w = 9, h = 5) ggsave(file.path("figures", name), plot, width = w, height = h, dpi = 200)

diag_tbl <- summarise_draws(m_main, "mean", "rhat", "ess_bulk", "ess_tail") |>
  filter(variable %in% key_pars) |>
  mutate(parameter = nice[variable], across(where(is.numeric), \(x) round(x, 3))) |>
  select(parameter, mean, rhat, ess_bulk, ess_tail)
write_csv(diag_tbl, "output/diagnostics_main.csv")
cat("\n== Diagnostics (main model) ==\n"); print(diag_tbl)

np <- nuts_params(m_main)
cat("Divergent transitions:", sum(np$Value[np$Parameter == "divergent__"]), "\n")

p_trace <- mcmc_trace(as_draws_array(m_main), pars = key_pars[1:4],
                      facet_args = list(ncol = 2, labeller = as_labeller(nice))) +
  labs(title = "Trace plots: 4 chains overlap and mix well")
ggsave_("04_trace_plots.png", p_trace, 10, 6)

all_pars <- summarise_draws(m_main, "rhat", "ess_bulk")
run1_int <- summarise_draws(m_run1, "rhat", "ess_bulk") |> filter(variable == "b_Intercept")
fix_tbl <- tibble(
  run = c("Run 1: 1,000 draws/chain", "Final: 4,000 draws/chain"),
  rhat_intercept = round(c(run1_int$rhat, filter(all_pars, variable == "b_Intercept")$rhat), 3),
  ess_intercept  = round(c(run1_int$ess_bulk, filter(all_pars, variable == "b_Intercept")$ess_bulk)))
write_csv(fix_tbl, "output/diagnostics_run1_vs_final.csv")
print(fix_tbl)

p_rhat <- mcmc_rhat(rhat(m_main)) + labs(title = "R-hat for all parameters (all < 1.01)")
ggsave_("05_rhat_all.png", p_rhat, 8, 4)
p_neff <- mcmc_neff(neff_ratio(m_main)) + labs(title = "Effective sample size ratio, all parameters")
ggsave_("06_ess_ratio_all.png", p_neff, 8, 4)

set.seed(450)
yrep_prior <- exp(posterior_predict(m_prior, ndraws = 200))
p_priorpc <- tibble(gal = c(yrep_prior)) |>
  filter(gal > 1, gal < 1e5) |>
  ggplot(aes(gal)) +
  geom_density(fill = "grey80", colour = NA) +
  geom_density(data = gas, aes(gas_gal_pp), colour = "firebrick", linewidth = 1) +
  scale_x_log10(labels = scales::comma) + coord_cartesian(xlim = c(50, 5000)) +
  labs(title = "Prior predictive check: priors allow a wide but realistic range",
       subtitle = "Grey = simulated from priors only, red = observed data",
       x = "Gallons per person per year (log scale)", y = NULL)
ggsave_("07_prior_predictive.png", p_priorpc)

p_ppc <- pp_check(m_main, ndraws = 100) +
  labs(title = "Posterior predictive check", subtitle = "Light lines = 100 simulated datasets, dark = observed",
       x = "log(gallons per person)")
ggsave_("08_ppc_density.png", p_ppc)

yrep <- exp(posterior_predict(m_main, ndraws = 1000))
yr_idx <- split(seq_len(nrow(gas)), gas$year)
avg_rep <- sapply(yr_idx, \(i) rowMeans(yrep[, i]))
ppc_nat <- tibble(year = as.integer(names(yr_idx)),
                  lo = apply(avg_rep, 2, quantile, 0.025),
                  mid = apply(avg_rep, 2, median),
                  hi = apply(avg_rep, 2, quantile, 0.975)) |>
  left_join(gas |> group_by(year) |> summarise(obs = mean(gas_gal_pp)), by = "year")

nocovid <- gas |> mutate(covid2020 = 0, post_covid = 0)
ep_nc <- exp(posterior_epred(m_main, newdata = nocovid, ndraws = 1000))
avg_nc <- sapply(yr_idx, \(i) rowMeans(ep_nc[, i]))
ppc_nat <- ppc_nat |> mutate(nc_mid = apply(avg_nc, 2, median),
                             nc_lo = apply(avg_nc, 2, quantile, 0.025),
                             nc_hi = apply(avg_nc, 2, quantile, 0.975))
write_csv(ppc_nat |> mutate(across(where(is.double), \(x) round(x, 1))), "output/national_fit_and_counterfactual.csv")

p_nat <- ggplot(ppc_nat, aes(year)) +
  geom_ribbon(aes(ymin = lo, ymax = hi, fill = "Model: 95% predictive band"), alpha = 0.3) +
  geom_line(data = filter(ppc_nat, year >= 2019), aes(y = nc_mid, colour = "Model: if no COVID"),
            linetype = "dashed", linewidth = 1) +
  geom_line(aes(y = obs, colour = "Observed average"), linewidth = 1.1) +
  geom_point(aes(y = obs, colour = "Observed average")) +
  scale_fill_manual(values = "steelblue", name = NULL) +
  scale_colour_manual(values = c("Observed average" = "black", "Model: if no COVID" = "darkorange"), name = NULL) +
  labs(title = "Model fit and the 'no-COVID' scenario (average of 50 states)",
       x = "Year", y = "Gallons per person per year") +
  theme(legend.position = "bottom")
ggsave_("09_ppc_national_counterfactual.png", p_nat)

ex_states <- c("CA", "NY", "TX", "WY")
ppc_st <- map_dfr(ex_states, \(s) {
  i <- which(gas$state == s)
  tibble(state = s, year = gas$year[i], obs = gas$gas_gal_pp[i],
         lo = apply(yrep[, i], 2, quantile, 0.025), mid = apply(yrep[, i], 2, median),
         hi = apply(yrep[, i], 2, quantile, 0.975))
})
p_st <- ggplot(ppc_st, aes(year)) +
  geom_ribbon(aes(ymin = lo, ymax = hi), fill = "steelblue", alpha = 0.3) +
  geom_line(aes(y = mid), colour = "steelblue4") +
  geom_point(aes(y = obs), size = 1.3) +
  facet_wrap(~state, scales = "free_y") +
  labs(title = "Posterior predictions (blue band) vs observed (dots), example states",
       x = "Year", y = "Gallons per person")
ggsave_("10_ppc_example_states.png", p_st, 10, 6)

dr <- as_draws_df(m_main)
res <- tibble(
  question = c("RQ1 Long-term trend (per decade)", "RQ2 COVID drop in 2020", "RQ3 Post-COVID shift (2021-24)"),
  parameter = c("theta1", "theta2", "theta3"),
  draws = list(dr$b_year_c, dr$b_covid2020, dr$b_post_covid)
) |>
  mutate(
    mean_log  = map_dbl(draws, mean),
    median_log = map_dbl(draws, median),
    l95_log   = map_dbl(draws, quantile, 0.025),
    u95_log   = map_dbl(draws, quantile, 0.975),
    pct_mean  = map_dbl(draws, \(d) mean(pct(d))),
    pct_l95   = map_dbl(draws, \(d) quantile(pct(d), 0.025)),
    pct_u95   = map_dbl(draws, \(d) quantile(pct(d), 0.975)),
    prob_negative = map_dbl(draws, \(d) mean(d < 0))
  ) |>
  select(-draws) |>
  mutate(across(where(is.double), \(x) round(x, 3)))
write_csv(res, "output/posterior_results.csv")
cat("\n== Posterior results ==\n"); print(res, width = Inf)

other <- summarise_draws(m_main, "mean", "median", ~quantile(.x, c(0.025, 0.975))) |>
  filter(variable %in% key_pars) |> mutate(parameter = nice[variable]) |>
  mutate(across(where(is.numeric), \(x) round(x, 3)))
write_csv(other, "output/posterior_all_key_parameters.csv")

p_post <- tibble(`theta1: trend per decade` = pct(dr$b_year_c),
                 `theta2: COVID 2020` = pct(dr$b_covid2020),
                 `theta3: post-COVID 2021-24` = pct(dr$b_post_covid)) |>
  pivot_longer(everything()) |>
  ggplot(aes(value)) +
  geom_density(fill = "steelblue", alpha = 0.6, colour = NA) +
  geom_vline(xintercept = 0, linetype = "dashed") +
  facet_wrap(~name, scales = "free", ncol = 3) +
  labs(title = "Posterior distributions (as % change in gallons per person)",
       subtitle = "All three are entirely below 0", x = "% change", y = NULL)
ggsave_("11_posteriors_pct.png", p_post, 11, 4)

st <- coef(m_main, summary = FALSE)$state[, , "year_c"]
state_tr <- tibble(state = colnames(st),
                   mean = pct(colMeans(st)) ,
                   lo = apply(pct(st), 2, quantile, 0.025),
                   hi = apply(pct(st), 2, quantile, 0.975),
                   prob_decline = colMeans(st < 0)) |>
  arrange(mean)
write_csv(state_tr |> mutate(across(where(is.double), \(x) round(x, 3))), "output/state_trends.csv")
p_states <- ggplot(state_tr, aes(mean, reorder(state, mean))) +
  geom_vline(xintercept = 0, linetype = "dashed") +
  geom_vline(xintercept = mean(pct(dr$b_year_c)), colour = "firebrick") +
  geom_errorbar(aes(xmin = lo, xmax = hi), width = 0, colour = "steelblue") +
  geom_point(size = 1.5) +
  labs(title = "Trend per decade by state (95% credible intervals)",
       subtitle = "Red line = national average trend", x = "% change per decade", y = NULL) +
  theme(axis.text.y = element_text(size = 7))
ggsave_("12_state_trends.png", p_states, 8, 9)

ols_pooled <- lm(log_gas_pp ~ year_c + covid2020 + post_covid, data = gas)
ols_fe     <- lm(log_gas_pp ~ year_c * state + covid2020 + post_covid, data = gas)
ci <- confint(ols_pooled); cife <- confint(ols_fe)
fe_slopes <- coef(ols_fe)["year_c"] + c(0, coef(ols_fe)[grep("^year_c:state", names(coef(ols_fe)))])

bayes_row <- function(m, label) {
  s <- fixef(m)[c("year_c", "covid2020", "post_covid"), ]
  tibble(model = label, parameter = c("theta1", "theta2", "theta3"),
         estimate = s[, "Estimate"], lower95 = s[, "Q2.5"], upper95 = s[, "Q97.5"])
}
cmp <- bind_rows(
  bayes_row(m_main, "Bayesian hierarchical (main)"),
  bayes_row(m_pooled, "Bayesian pooled"),
  tibble(model = "OLS pooled", parameter = c("theta1", "theta2", "theta3"),
         estimate = coef(ols_pooled)[2:4], lower95 = ci[2:4, 1], upper95 = ci[2:4, 2]),
  tibble(model = "OLS separate line per state", parameter = c("theta1", "theta2", "theta3"),
         estimate = c(mean(fe_slopes), coef(ols_fe)[c("covid2020", "post_covid")]),
         lower95 = c(NA, cife[c("covid2020", "post_covid"), 1]),
         upper95 = c(NA, cife[c("covid2020", "post_covid"), 2]))
) |> mutate(across(where(is.double), \(x) round(x, 3)))
write_csv(cmp, "output/bayes_vs_ols.csv")
cat("\n== Bayesian vs OLS ==\n"); print(cmp, n = Inf)

loo_cmp <- loo_compare(loo(m_main), loo(m_pooled))
print(loo_cmp)
write.csv(as.data.frame(loo_cmp), "output/loo_comparison.csv")

sens <- bind_rows(
  bayes_row(m_tight, "Tight: Normal(0, 0.05)"),
  bayes_row(m_main,  "Main: Normal(0, 0.25)"),
  bayes_row(m_wide,  "Wide: Normal(0, 2)")
) |> mutate(across(where(is.double), \(x) round(x, 3)))
write_csv(sens, "output/prior_sensitivity.csv")
cat("\n== Prior sensitivity ==\n"); print(sens, n = Inf)

p_sens <- sens |>
  mutate(across(c(estimate, lower95, upper95), pct),
         parameter = recode(parameter, theta1 = "theta1: trend/decade", theta2 = "theta2: COVID 2020",
                            theta3 = "theta3: post-COVID"),
         model = factor(model, levels = rev(unique(model)))) |>
  ggplot(aes(estimate, model)) +
  geom_errorbar(aes(xmin = lower95, xmax = upper95), width = 0.2, colour = "steelblue") +
  geom_point(size = 2) +
  facet_wrap(~parameter, scales = "free_x") +
  labs(title = "Prior sensitivity: results barely change across priors",
       x = "% change (posterior mean, 95% CI)", y = "Prior on thetas")
ggsave_("13_prior_sensitivity.png", p_sens, 11, 4)

cat("\nDone. Figures in figures/, tables in output/.\n")

gas$resid <- residuals(m_main)[, "Estimate"]
ac <- gas |> group_by(state) |> arrange(year, .by_group = TRUE) |>
  summarise(lag1 = cor(resid[-1], resid[-n()]))
ac_summary <- tibble(median_lag1_autocorrelation = round(median(ac$lag1), 2),
                     share_states_above_0.3 = round(mean(ac$lag1 > 0.3), 2))
write_csv(ac_summary, "output/residual_autocorrelation.csv")
cat("\n== Residual autocorrelation (limitation) ==\n"); print(ac_summary)

m_ar <- readRDS("output/fits/m_ar1.rds")
rob <- bind_rows(bayes_row(m_main, "Main (independent errors)"),
                 bayes_row(m_ar,   "Robustness (AR(1) errors)")) |>
  mutate(pct_estimate = pct(estimate), pct_lower95 = pct(lower95), pct_upper95 = pct(upper95)) |>
  mutate(across(where(is.double), \(x) round(x, 3)))
write_csv(rob, "output/robustness_ar1.csv")
cat("\n== Robustness: AR(1) ==\n"); print(rob, width = Inf)
ar_diag <- summarise_draws(m_ar, "rhat", "ess_bulk") |> filter(!grepl("^r_|^z_|^L_|^lp|^lprior|^Intercept$|^err", variable))
cat("AR(1) model: max R-hat", round(max(ar_diag$rhat, na.rm = TRUE), 3),
    " min bulk ESS", round(min(ar_diag$ess_bulk, na.rm = TRUE)), "\n")

writeLines(capture.output(sessionInfo()), "output/session_info.txt")
