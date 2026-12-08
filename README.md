# Has U.S. Gasoline Use Recovered from COVID-19? A Bayesian Hierarchical Analysis

Bayesian analysis with MCMC of per-person transportation gasoline use in the 50 U.S. states, 2000–2024.

## Research question

**Main:** How has per-person gasoline use in U.S. states changed from 2000 to 2024?

1. **Long-term trend:** How much has gasoline use per person changed over time?
2. **COVID drop:** How much did it drop in 2020?
3. **Recovery:** Has it returned to its pre-COVID trend in 2021–2024?

## Data

U.S. Energy Information Administration (EIA), *State Energy Data System (SEDS) 1960–2024*, "Consumption in physical units" CSV.
<https://www.eia.gov/state/seds/> (file: <https://www.eia.gov/state/seds/sep_use/total/csv/use_all_phy.csv>)

- `MGACP`: motor gasoline consumed by the transportation sector (thousand barrels)
- `TPOPP`: resident population (thousands)
- Response: gallons per person = MGACP / TPOPP × 42, modeled on the log scale
- 50 states × 25 years = 1,250 observations (U.S. total and DC excluded)

## How to run

Requirements: R (tested with R 4.5.2) and the packages `tidyverse`, `brms` (Stan backend `rstan`), `bayesplot`, `posterior`, `loo`.

```r
install.packages(c("tidyverse", "brms", "bayesplot", "posterior", "loo"))
```

**Windows:** Stan needs a C++ compiler. Install **Rtools** for your R version (Rtools45 for R 4.5.x) from <https://cran.r-project.org/bin/windows/Rtools/>, then restart R. **Mac:** install the Xcode command line tools (`xcode-select --install`).

**Easiest way (any OS):** open `450-Project.Rproj` in RStudio, which sets the working folder, then run `source("run_all.R")` in the console.

Then, from this folder:

```bash
Rscript run_all.R
```

The first run takes about 5–10 minutes because Stan compiles the models. The fitted models are saved in `output/fits/`, and later runs load them instead of refitting. To refit from scratch, delete `output/fits/`.

| Script | What it does |
|---|---|
| `scripts/01_prepare_data.R` | Downloads the raw EIA file and builds `data/clean/gas_per_person_2000_2024.csv` |
| `scripts/02_explore_data.R` | Data overview plots and summary tables |
| `scripts/03_fit_models.R` | Fits all Bayesian models with MCMC (main, pooled, prior-only, prior sensitivity, AR(1) robustness) |
| `scripts/04_diagnostics_and_results.R` | Diagnostics, posterior results, Bayesian vs OLS, prior sensitivity, all figures |

Outputs: figures go in `figures/` and tables in `output/`.

## Model

$$
\log(\text{gal per person})_{s,t} \sim \mathcal{N}(\mu_{s,t}, \sigma), \quad
\mu_{s,t} = \alpha_s + \theta_{1,s}\,\text{year}_t + \theta_2\,\text{COVID2020}_t + \theta_3\,\text{PostCOVID}_t
$$

$$
(\alpha_s, \theta_{1,s}) \sim \text{MVN}\big((\alpha, \theta_1), \Sigma\big)
$$

Response: log gallons per person. Predictors: year (centered at 2012, in decades), COVID-2020 indicator, post-COVID (2021–2024) indicator, with state as the grouping factor. Possible confounders that are **not** modeled: gasoline prices, vehicle fuel efficiency and EV adoption, income and the economy, remote work. The model describes the change; it does not explain its causes.

Priors: α ~ N(6.1, 0.5); θ ~ N(0, 0.25); state SDs ~ Exp(5); σ ~ Exp(10); correlation ~ LKJ(2).
MCMC: NUTS (Stan), 4 chains, 5,000 iterations each (1,000 warmup), so 16,000 posterior draws; `adapt_delta = 0.95`; seed 450.

## References

- U.S. Energy Information Administration. (2026). *State Energy Data System (SEDS): 1960–2024* [Data set]. https://www.eia.gov/state/seds/ (released June 26, 2026; accessed December 2026)
- Bürkner, P.-C. (2017). brms: An R package for Bayesian multilevel models using Stan. *Journal of Statistical Software, 80*(1), 1–28.
- Stan Development Team. (2024). *RStan: the R interface to Stan* (R package version 2.32.7). https://mc-stan.org/
- Gabry, J., & Mahr, T. (2024). *bayesplot: Plotting for Bayesian models* (R package). https://mc-stan.org/bayesplot/
- R Core Team. (2025). *R: A language and environment for statistical computing* (Version 4.5.2). R Foundation for Statistical Computing.

Exact package versions are in `output/session_info.txt`.

## AI assistance disclosure

We used Claude (Anthropic), an AI assistant, to help with dataset selection, and drafting explanations.
