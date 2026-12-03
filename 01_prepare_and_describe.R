# =============================================================================
# Religion in Romania, 2036 — Step 1: prepare data and describe
# Believing, belonging and practice by survey wave and by birth cohort
#
# Data: WVS Trend File 1981-2022, v4.1 (Stata), World Values Survey Association
# Run from the project folder (religion2036/), e.g. open it as an RStudio
# project or call setwd("C:/Users/User/Documents/religion2036") first.
# =============================================================================

# install.packages(c("haven", "dplyr", "tidyr", "ggplot2", "readr"))  # once
library(haven)
library(dplyr)
library(tidyr)
library(ggplot2)
library(readr)

dir.create("results/figures", showWarnings = FALSE, recursive = TRUE)

# ---- 1. Load only the variables we need ------------------------------------
vars <- c("S002VS",  # wave (chronology of EVS-WVS waves)
          "S003",    # country (ISO numeric; Romania = 642)
          "S020",    # year of survey
          "S017",    # weight
          "X002",    # year of birth
          "F025",    # religious denomination (0 = none)          -> belonging
          "F028",    # attendance at religious services           -> practice
          "F050",    # believes in God (not asked in WVS wave 5)  -> believing (extra)
          "F063")    # importance of God in life, 1-10            -> believing (main)

raw <- read_dta("data/Trends_VS_1981_2022_Stata_v4_1.dta",
                col_select = any_of(vars))

missing_vars <- setdiff(vars, names(raw))
if (length(missing_vars) > 0) stop("Not found in file: ", paste(missing_vars, collapse = ", "))

ro <- raw %>% filter(S003 == 642)
rm(raw); invisible(gc())

# ---- 2. Check the codes before recoding ------------------------------------
# Look at this output once: the recodes below assume
#   F025: 0 = "Do not belong to a denomination"
#   F028: 1-3 = more than once a week / once a week / once a month
#   F050: 1 = Yes
#   F063: 1 = not at all important ... 10 = very important
#   negative codes = don't know / no answer / not asked
cat("\n=== Interviews per wave and year (Romania) ===\n")
print(count(ro, S002VS, S020))
for (v in c("F025", "F028", "F050", "F063")) {
  cat("\n=== Value labels:", v, "===\n")
  print(attr(ro[[v]], "labels"))
}

# ---- 3. Recode --------------------------------------------------------------
neg_to_na <- function(x) {
  x <- as.numeric(zap_labels(x))
  x[x < 0] <- NA
  x
}

ro <- ro %>%
  mutate(across(c(S020, S017, X002, F025, F028, F050, F063), neg_to_na),
         wave   = as.integer(zap_labels(S002VS)),
         year   = S020,
         weight = ifelse(is.na(S017), 1, S017),
         # the four indicators (1 = yes, 0 = no, NA = missing)
         believe_important = as.numeric(F063 >= 7),
         believe_god       = as.numeric(F050 == 1),
         belong            = as.numeric(F025 != 0),
         practice          = as.numeric(F028 <= 3),
         cohort = cut(X002,
                      breaks = c(-Inf, 1929, 1939, 1949, 1959, 1969, 1979, 1989, Inf),
                      labels = c("before 1930", "1930s", "1940s", "1950s",
                                 "1960s", "1970s", "1980s", "1990 and later")))

# one year label per wave (fieldwork can spill over two calendar years)
ro <- ro %>%
  group_by(wave) %>%
  mutate(year_wave = round(median(year, na.rm = TRUE))) %>%
  ungroup()

# person-level file for the forecast script (kept in data/, not published)
saveRDS(ro %>% select(wave, year_wave, X002, cohort, weight,
                      believe_important, believe_god, belong, practice),
        "data/romania_clean.rds")

indicator_labels <- c(
  believe_important = "Believing: God is important (7-10 of 10)",
  believe_god       = "Believing: believes in God",
  belong            = "Belonging: has a religious denomination",
  practice          = "Practice: attends services monthly or more"
)

# one row per person x indicator
long <- ro %>%
  mutate(year = year_wave) %>%
  select(wave, year, cohort, weight, all_of(names(indicator_labels))) %>%
  pivot_longer(all_of(names(indicator_labels)),
               names_to = "indicator", values_to = "value") %>%
  filter(!is.na(value))

weighted_share <- function(d) {
  d %>%
    summarise(share = weighted.mean(value, weight),
              n     = n(),
              .groups = "drop") %>%
    mutate(se = sqrt(share * (1 - share) / n),
           lo = pmax(0, share - 1.96 * se),
           hi = pmin(1, share + 1.96 * se))
}

# ---- 4. Shares by wave -------------------------------------------------------
by_wave <- long %>%
  group_by(indicator, wave, year) %>%
  weighted_share()

# ---- 5. Shares by birth cohort and wave --------------------------------------
by_cohort_wave <- long %>%
  filter(!is.na(cohort)) %>%
  group_by(indicator, cohort, wave, year) %>%
  weighted_share() %>%
  filter(n >= 30)   # drop cells too small to trust

write_csv(by_wave,        "results/shares_by_wave.csv")
write_csv(by_cohort_wave, "results/shares_by_cohort_wave.csv")

# ---- 6. Figures --------------------------------------------------------------
theme_set(theme_minimal(base_size = 11) +
            theme(panel.grid.minor = element_blank(),
                  legend.position = "bottom"))

p_wave <- ggplot(by_wave, aes(year, share)) +
  geom_line(linewidth = 0.7, colour = "#3182bd") +
  geom_pointrange(aes(ymin = lo, ymax = hi), colour = "#3182bd", size = 0.3) +
  facet_wrap(~ indicator, labeller = as_labeller(indicator_labels), ncol = 2) +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1)) +
  labs(title = "Religion in Romania by survey wave",
       subtitle = "Weighted shares with 95% confidence intervals",
       x = "Survey year", y = NULL,
       caption = "Source: WVS Trend File 1981-2022 v4.1")
ggsave("results/figures/01_shares_by_wave.png", p_wave, width = 8, height = 6, dpi = 200)

# ordered survey years -> one hue, light to dark
year_cols <- c("#9ecae1", "#6baed6", "#3182bd", "#08519c", "#08306b")
year_cols <- tail(year_cols, n_distinct(by_cohort_wave$year))

p_cohort <- ggplot(by_cohort_wave,
                   aes(cohort, share, colour = factor(year), group = factor(year))) +
  geom_line(linewidth = 0.7) +
  geom_point(size = 2) +
  facet_wrap(~ indicator, labeller = as_labeller(indicator_labels), ncol = 2) +
  scale_colour_manual(values = year_cols, name = "Survey year") +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1)) +
  labs(title = "Religion in Romania by birth cohort",
       subtitle = "Each line is one survey wave; cells with fewer than 30 respondents dropped",
       x = "Birth cohort", y = NULL,
       caption = "Source: WVS Trend File 1981-2022 v4.1") +
  theme(axis.text.x = element_text(angle = 45, hjust = 1))
ggsave("results/figures/02_shares_by_cohort.png", p_cohort, width = 9, height = 7, dpi = 200)

# ---- 7. Print the tables (copy this output to Claude) -----------------------
cat("\n=== Shares by wave ===\n")
by_wave %>%
  mutate(share = round(100 * share, 1)) %>%
  select(indicator, year, share, n) %>%
  pivot_wider(names_from = year, values_from = c(share, n), names_sort = TRUE) %>%
  print(width = Inf)

cat("\n=== Shares by cohort and wave (%) ===\n")
by_cohort_wave %>%
  mutate(share = round(100 * share, 1)) %>%
  select(indicator, cohort, year, share) %>%
  pivot_wider(names_from = year, values_from = share, names_sort = TRUE) %>%
  print(n = Inf, width = Inf)
