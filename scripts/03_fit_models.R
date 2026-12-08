library(tidyverse)
library(brms)

dir.create("output/fits", recursive = TRUE, showWarnings = FALSE)
gas <- read_csv("data/clean/gas_per_person_2000_2024.csv", show_col_types = FALSE)

mcmc <- list(chains = 4, iter = 5000, warmup = 1000, cores = 4, seed = 450,
             control = list(adapt_delta = 0.95))

priors_main <- c(
  prior(normal(6.1, 0.5),  class = Intercept),
  prior(normal(0, 0.25),   class = b),
  prior(exponential(5),    class = sd),
  prior(exponential(10),   class = sigma),
  prior(lkj(2),            class = cor)
)

priors_tight <- priors_main
priors_tight$prior[priors_tight$class == "b"] <- "normal(0, 0.05)"
priors_wide  <- priors_main
priors_wide$prior[priors_wide$class == "b"]   <- "normal(0, 2)"

f_main   <- bf(log_gas_pp ~ year_c + covid2020 + post_covid + (1 + year_c | state))
f_pooled <- bf(log_gas_pp ~ year_c + covid2020 + post_covid)

fit <- function(formula, prior, file, ...) {
  do.call(brm, c(list(formula = formula, data = gas, family = gaussian(),
                      prior = prior, file = file, refresh = 0), modifyList(mcmc, list(...))))
}

m_run1 <- fit(f_main, priors_main, "output/fits/m_main_run1_2000iter", iter = 2000)

m_prior <- fit(f_main, priors_main, "output/fits/m_prior_only", sample_prior = "only")

m_main <- fit(f_main, priors_main, "output/fits/m_main")

priors_pooled <- priors_main[priors_main$class %in% c("Intercept", "b", "sigma"), ]
m_pooled <- fit(f_pooled, priors_pooled, "output/fits/m_pooled")

m_tight <- fit(f_main, priors_tight, "output/fits/m_tight")
m_wide  <- fit(f_main, priors_wide,  "output/fits/m_wide")

print(summary(m_main))

priors_ar <- c(priors_main, prior(normal(0, 0.5), class = ar))
m_ar <- fit(update(f_main, . ~ . + ar(time = year, gr = state, p = 1)),
            priors_ar, "output/fits/m_ar1")
print(summary(m_ar))
