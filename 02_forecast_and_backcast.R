# =============================================================================
# Religion in Romania, 2036 — Step 2: forecast to 2036 and back-cast test
#
# Model (one per indicator, fitted on respondents):
#   logit P(yes) = a + b * birth year + period effect of the survey wave
#   - birth year captures generational (cohort) differences
#   - the wave effect captures what changes for everyone at once (period)
#   - there is NO age term: age = period - cohort, so age, period and cohort
#     cannot all be estimated (the APC identification problem). We assume
#     people do not change their religiosity just by growing older.
#
# Two scenarios for 2036:
#   "stable": each birth cohort keeps its latest (2018) level; change comes
#             only from cohort replacement (older cohorts die out, new ones
#             come of age), using Eurostat's projected age structure for 2036
#   "trend":  cohort replacement + the period change between the last two
#             waves continues at the same pace to 2036
#   "damped": like "trend", but the period change weakens every year
#             (damped trend, factor PHI per year): trends rarely keep full
#             speed for two decades
#   "revival": cohort replacement + the period level returns to the most
#             religious wave after the first one (the first wave is the
#             reference category; for belonging it is 100%, so its own effect
#             cannot be estimated)
# Main range = 5th percentile of the lowest to the 95th percentile of the
# highest of the stable, damped and revival scenarios; the wide range also
# includes the undamped trend. Percentiles come from a bootstrap
# (respondents resampled within each wave).
#
# Back-cast: the same model, fitted WITHOUT the last wave, predicts the last
# wave; we compare the prediction with what the survey actually measured.
#
# Data: WVS Trend File 1981-2022 v4.1; Eurostat EUROPOP2025 (proj_25np),
# baseline projection, population of Romania on 1 January 2036 by age.
# =============================================================================

library(dplyr)
library(tidyr)
library(ggplot2)
library(readr)

set.seed(2036)
B <- 200     # bootstrap replications (200 is enough for 90% intervals)
PHI <- 0.9   # damping factor per year for the "damped" scenario:
             # year 1 keeps 90% of the yearly change, year 2 81%, and so on;
             # over 18 years this adds up to about 7.7 years of full change

if (!file.exists("data/romania_clean.rds")) source("01_prepare_and_describe.R")
ro <- readRDS("data/romania_clean.rds")

# adults in 2036; someone aged A on 1 Jan 2036 was born around 2035 - A
pop2036 <- read_csv("data/eurostat_europop2025_RO_2036.csv", show_col_types = FALSE) %>%
  filter(age >= 18) %>%
  mutate(birth = 2035 - age)

indicator_labels <- c(
  believe_important = "Believing: God is important (7-10 of 10)",
  believe_god       = "Believing: believes in God",
  belong            = "Belonging: has a religious denomination",
  practice          = "Practice: attends services monthly or more"
)

# ---- helpers -----------------------------------------------------------------
make_data <- function(ind) {
  ro %>%
    transmute(value = .data[[ind]], birth = X002, year = year_wave, weight) %>%
    filter(!is.na(value), !is.na(birth))
}

fit_model <- function(d) {
  suppressWarnings(
    glm(value ~ I((birth - 1960) / 10) + factor(year),
        family = quasibinomial(), weights = weight, data = d)
  )
}

predict_share <- function(fit, years, birth, w, target_year, scenario) {
  cf <- coef(fit); cf[is.na(cf)] <- 0
  eff <- sapply(years, function(y) {
    nm <- paste0("factor(year)", y)
    if (nm %in% names(cf)) cf[[nm]] else 0     # first wave = reference (0)
  })
  n <- length(years)
  slope  <- (eff[n] - eff[n - 1]) / (years[n] - years[n - 1])   # per year, logit scale
  h <- round(target_year - years[n])                 # years ahead
  period <- switch(scenario,
                   stable  = eff[n],
                   trend   = eff[n] + slope * h,
                   damped  = eff[n] + slope * sum(PHI^(seq_len(h))),
                   revival = max(eff[-1]))
  eta <- cf[[1]] + cf[[2]] * (birth - 1960) / 10 + period
  sum(w * plogis(eta)) / sum(w)
}

run_scenarios <- function(d, target) {
  years <- sort(unique(d$year))
  fit <- fit_model(d)
  sapply(c(stable = "stable", damped = "damped", trend = "trend", revival = "revival"), function(s)
    predict_share(fit, years, target$birth, target$w, target$year, s))
}

resample_within_waves <- function(d) {
  d %>% group_by(year) %>% slice_sample(prop = 1, replace = TRUE) %>% ungroup()
}

with_bootstrap <- function(d, target) {
  est <- run_scenarios(d, target)
  bs  <- t(replicate(B, run_scenarios(resample_within_waves(d), target)))
  tibble(scenario = names(est),
         estimate = unname(est),
         lo = apply(bs, 2, quantile, 0.05),
         hi = apply(bs, 2, quantile, 0.95))
}

# ---- forecast and back-cast for each indicator ---------------------------------
forecast <- list(); backcast <- list(); observed <- list()

for (ind in names(indicator_labels)) {
  cat("Working on", ind, "...\n")
  d <- make_data(ind)

  observed[[ind]] <- d %>%
    group_by(year) %>%
    summarise(share = weighted.mean(value, weight), .groups = "drop") %>%
    mutate(indicator = ind)

  # forecast to 2036 with the projected population as the target
  target_2036 <- list(birth = pop2036$birth, w = pop2036$population_2036, year = 2036)
  forecast[[ind]] <- with_bootstrap(d, target_2036) %>% mutate(indicator = ind)

  # back-cast: hide the last wave, predict it for the people actually surveyed then
  last_year <- max(d$year)
  train <- filter(d, year < last_year)
  test  <- filter(d, year == last_year)
  target_test <- list(birth = test$birth, w = test$weight, year = last_year)
  backcast[[ind]] <- with_bootstrap(train, target_test) %>%
    mutate(indicator = ind,
           year      = last_year,
           trained_on = paste(sort(unique(train$year)), collapse = ", "),
           actual    = weighted.mean(test$value, test$weight))
}

observed <- bind_rows(observed)
forecast <- bind_rows(forecast)
backcast <- bind_rows(backcast) %>% mutate(error_pp = 100 * (estimate - actual))

# ---- summary tables -------------------------------------------------------------
pct <- function(x) round(100 * x, 1)

summary_2036 <- forecast %>%
  group_by(indicator) %>%
  summarise(stable = pct(estimate[scenario == "stable"]),
            damped = pct(estimate[scenario == "damped"]),
            trend  = pct(estimate[scenario == "trend"]),
            revival = pct(estimate[scenario == "revival"]),
            # main range: stable, damped and revival scenarios
            range_low  = pct(min(lo[scenario != "trend"])),
            range_high = pct(max(hi[scenario != "trend"])),
            # wide range: also includes the undamped trend
            wide_low   = pct(min(lo)),
            wide_high  = pct(max(hi)),
            .groups = "drop") %>%
  left_join(observed %>% filter(year == max(year)) %>%
              transmute(indicator, observed_2018 = pct(share)),
            by = "indicator") %>%
  select(indicator, observed_2018, stable, damped, trend, revival,
         range_low, range_high, wide_low, wide_high)

write_csv(forecast,     "results/forecast_2036_scenarios.csv")
write_csv(summary_2036, "results/forecast_2036_summary.csv")
write_csv(backcast,     "results/backcast.csv")

# ---- figures ------------------------------------------------------------------
theme_set(theme_minimal(base_size = 11) +
            theme(panel.grid.minor = element_blank(), legend.position = "bottom"))

scenario_order <- c("stable", "damped", "trend", "revival")
scenario_cols  <- c(stable = "#3182bd", damped = "#756bb1",
                    trend = "#e6550d", revival = "#31a354")
scenario_names <- c(stable  = "Stable cohorts (replacement only)",
                    damped  = "Damped trend",
                    trend   = "Recent trend continues",
                    revival = "Revival (back to the most religious recent wave)")

fc_plot <- forecast %>%
  mutate(x = unname(c(stable = 2034.5, damped = 2035.5,
                      trend = 2036.5, revival = 2037.5)[scenario]))
last_obs <- observed %>% group_by(indicator) %>% filter(year == max(year)) %>% ungroup()
connectors <- fc_plot %>%
  left_join(last_obs %>% select(indicator, year0 = year, share0 = share), by = "indicator")

p_fc <- ggplot() +
  geom_line(data = observed, aes(year, share), colour = "#374151", linewidth = 0.7) +
  geom_point(data = observed, aes(year, share), colour = "#374151", size = 2) +
  geom_segment(data = connectors,
               aes(x = year0, y = share0, xend = x, yend = estimate, colour = scenario),
               linetype = "dashed", linewidth = 0.5) +
  geom_errorbar(data = fc_plot, aes(x = x, ymin = lo, ymax = hi, colour = scenario),
                width = 0.7, linewidth = 0.7) +
  geom_point(data = fc_plot, aes(x, estimate, colour = scenario), size = 2.5) +
  facet_wrap(~ indicator, labeller = as_labeller(indicator_labels), ncol = 2) +
  scale_colour_manual(values = scenario_cols, labels = scenario_names,
                      breaks = scenario_order, name = NULL) +
  guides(colour = guide_legend(nrow = 2)) +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1)) +
  scale_x_continuous(breaks = c(2000, 2010, 2018, 2036)) +
  labs(title = "Religion in Romania: observed 1998-2018 and forecast for 2036",
       subtitle = paste("Grey: survey data. Coloured: 2036 scenarios with 90% bootstrap intervals",
                        "(all refer to 2036; spread apart only so they do not overlap)", sep = "\n"),
       x = NULL, y = NULL,
       caption = "Sources: WVS Trend File 1981-2022 v4.1; Eurostat EUROPOP2025 (proj_25np)")
ggsave("results/figures/03_forecast_2036.png", p_fc, width = 9, height = 7, dpi = 200)

bc_plot <- backcast %>%
  mutate(label = indicator_labels[indicator],
         scenario = factor(scenario, levels = rev(scenario_order)))

p_bc <- ggplot(bc_plot, aes(y = scenario)) +
  geom_vline(aes(xintercept = actual), colour = "#374151", linewidth = 0.8) +
  geom_errorbar(aes(xmin = lo, xmax = hi, colour = scenario),
                orientation = "y", width = 0.25, linewidth = 0.7) +
  geom_point(aes(x = estimate, colour = scenario), size = 2.5) +
  facet_wrap(~ label, ncol = 1, scales = "free_x") +
  scale_colour_manual(values = scenario_cols, labels = scenario_names,
                      breaks = scenario_order, name = NULL) +
  guides(colour = guide_legend(nrow = 2)) +
  scale_x_continuous(labels = scales::percent) +
  scale_y_discrete(labels = NULL) +
  labs(title = "Back-cast: predicting the last wave from the earlier ones",
       subtitle = "Grey line: what the survey actually measured. Dots: model predictions with 90% intervals",
       x = NULL, y = NULL,
       caption = "Source: WVS Trend File 1981-2022 v4.1") +
  theme(axis.ticks.y = element_blank())
ggsave("results/figures/04_backcast.png", p_bc, width = 8, height = 7, dpi = 200)

# ---- print (copy this output to Claude) -------------------------------------------
cat("\n=== Forecast for 2036 (%), with range ===\n")
print(summary_2036, width = Inf)

cat("\n=== Back-cast (%) ===\n")
backcast %>%
  transmute(indicator, year, trained_on, scenario,
            predicted = pct(estimate), lo = pct(lo), hi = pct(hi),
            actual = pct(actual), error_pp = round(error_pp, 1)) %>%
  print(n = Inf, width = Inf)
