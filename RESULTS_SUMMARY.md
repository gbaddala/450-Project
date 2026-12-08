# Results Summary (plain language) and Slide Guide

## The answers in one minute

| Question | Answer | 95% credible interval | Probability it's a decrease |
|---|---|---|---|
| **RQ1: Long-term trend** | Gas use per person **falls about 5.3% per decade** (about 0.5% a year) | −6.5% to −4.1% | > 99.9% |
| **RQ2: COVID drop** | In 2020, gas use per person was **12.6% lower** than the trend predicts | −13.6% to −11.7% | > 99.9% |
| **RQ3: Recovery** | In 2021–2024 it is **still about 4% below** the pre-COVID trend, so **not fully recovered** | −4.7% to −3.3% | > 99.9% |

The model's "no-COVID" scenario predicts **428** gallons per person for the average state in 2024. The actual figure was **416**.

**States differ (hierarchical part):** 43 of 50 states clearly declined. California and Washington declined fastest (about −12% per decade). Only Alabama and Mississippi clearly **increased**, and the remaining 5 are unclear.

---

## Variables
- **Response:** log(gallons of gasoline per person), continuous
- **Predictors:** year (trend), COVID 2020 (0/1), post-COVID 2021–2024 (0/1); **group:** state
- **Possible confounders (not in the model):** gas prices, fuel efficiency and EVs, income and the economy, remote work. Say on the slides that the model measures **how much** use changed, not **why**.

## Model (the three pieces)

1. **Likelihood:** log(gallons per person)ₛₜ ~ Normal(μₛₜ, σ),
   μₛₜ = αₛ + θ₁ₛ·year + θ₂·COVID2020 + θ₃·PostCOVID
2. **Parameters:** αₛ (state baseline), θ₁ₛ (state trend), θ₂ (COVID drop), θ₃ (post-COVID shift), σ (noise). State values come from a national average (α, θ₁): this is the **hierarchical** part.
3. **Priors:**

| Prior | Why (one line) |
|---|---|
| α ~ Normal(6.1, 0.5) | log(450 gallons) = 6.1; allows about 170–1,200 gallons per person |
| θ ~ Normal(0, 0.25) | No assumed direction; 95% of the prior falls between about −39% and +65% change |
| State SDs ~ Exponential(5) | States differ, but not by huge amounts (mean 0.2, about 20%) |
| σ ~ Exponential(10) | Year-to-year noise around 10% or less |
| Correlation ~ LKJ(2) | Mild, neutral prior on how baseline and trend relate |

**Posterior ∝ Likelihood × Prior**, sampled with MCMC.

**Reading the numbers:** the model is on the log scale, so a coefficient θ means a change of (e^θ − 1) × 100%. For example, θ₂ = −0.135 corresponds to −12.6%.

---

## MCMC setup and diagnostics

- **Sampler:** NUTS (Stan, via brms in R). 4 chains, 5,000 iterations each, 1,000 warmup, so 16,000 draws. `adapt_delta = 0.95`.
- **Run 1 (2,000 iterations) flagged a problem:** the intercept had R-hat = 1.03 and ESS = 204. **Fix:** longer chains. **Final:** R-hat ≤ 1.008, smallest ESS = 750, **0 divergent transitions**. *(Mention this on the slides: it shows we actually checked.)*
- **Trace plots:** fuzzy caterpillars with the 4 chains overlapping.
- **Prior predictive check:** the priors allow a wide but realistic range.
- **Posterior predictive check:** simulated data matches the observed data, both nationally and for individual states.

## Bayesian vs frequentist (OLS)

| | θ₁ (trend) | θ₂ (COVID) | θ₃ (post-COVID) |
|---|---|---|---|
| Bayesian hierarchical | −0.055 [−0.067, −0.042] | −0.135 [−0.146, −0.124] | −0.041 [−0.048, −0.033] |
| Bayesian pooled | −0.055 [−0.072, −0.038] | −0.134 [−0.180, −0.086] | −0.040 [−0.072, −0.009] |
| OLS pooled | −0.055 [−0.071, −0.038] | −0.135 [−0.182, −0.088] | −0.041 [−0.072, −0.009] |

- **Same estimates:** with weak priors and 1,250 data points, the data dominates, so Bayes and OLS agree.
- **The hierarchical model is much more precise** because it accounts for differences between states. LOO cross-validation strongly prefers it (elpd difference = 1,772, SE = 43).
- **What Bayes adds:** direct probability statements (e.g. "> 99.9% probability gas use has not recovered to trend"), state-level estimates with uncertainty, and partial pooling.

## Prior sensitivity (bonus)
We refit the model with θ ~ Normal(0, 0.05) (tight) and Normal(0, 2) (wide). **The results barely change**, so the conclusions come from the data, not the priors.

## Limitations (say these!)
1. **Year-to-year correlation:** errors are correlated within states (median lag-1 correlation 0.56), so the main model's intervals are a bit too narrow. **Robustness check:** a model with AR(1) errors gives the same conclusions: trend −4.3% per decade, COVID −13.2%, post-COVID −4.9%.
2. **Describes what happened, not why.** EVs, fuel efficiency, prices and remote work are possible causes, but they aren't in the model.
3. **Gasoline is counted where it's sold, not where it's driven,** so cross-border buying (e.g. lower gas taxes) may explain states like Alabama.
4. **A straight-line trend is a simplification.** For example, it misses the 2008 recession dip.

---

## Slide guide (10–12 slides, about 1 minute each)

| # | Slide | Content | Figure |
|---|---|---|---|
| 1 | Title & team | Title, names | — |
| 2 | Motivation | Transportation is a big share of US energy; EVs, remote work, climate | `01_us_context_1960_2024.png` |
| 3 | Research question | Main RQ plus 3 sub-questions | — |
| 4 | Data | EIA SEDS, 50 states, 2000–2024, n = 1,250, gallons per person | `02_states_2000_2024.png` |
| 5 | Model & priors | Three pieces, prior table, Posterior ∝ Likelihood × Prior | (`07_prior_predictive.png` optional) |
| 6 | MCMC setup & diagnostics | Settings, run 1 vs final, R-hat/ESS table | `04_trace_plots.png` |
| 7 | Model fit | Posterior predictive check | `09_ppc_national_counterfactual.png` (or `10_ppc_example_states.png`) |
| 8 | Posterior results | Results table (%, CI, probability) | `11_posteriors_pct.png` |
| 9 | States differ | Hierarchical results | `12_state_trends.png` |
| 10 | Bayes vs OLS + prior sensitivity | Comparison table | `13_prior_sensitivity.png` |
| 11 | Conclusion & limitations | Answers to RQ1–3; four limitations | — |
| 12 | References | EIA SEDS citation, brms/Stan, R (copy from README "References"); AI disclosure | — |
