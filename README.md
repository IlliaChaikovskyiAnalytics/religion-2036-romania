# Religion in Europe, 2036: Romania

What will religion in Romania look like in 2036: who will believe, who will belong, and who will practise?

This repository calculates believing, belonging and practice by birth cohort and survey wave, forecasts each dimension to 2036 with a range, and tests the method with a back-cast.

## Main result

| Dimension | Indicator | 2018 (observed) | 2036 central | 2036 range |
|---|---|---|---|---|
| Believing | believes in God | 95.9% | 95.8% | 92.9–98.1% |
| Believing | God is important in life (7–10 of 10) | 84.1% | 72.5% | 64.6–91.3% |
| Belonging | has a religious denomination | 97.1% | 92.1% | 82.6–99.8% |
| Practice | attends religious services monthly or more | 44.2% | 41.9% | 34.5–48.2% |

Central estimate is the damped-trend scenario. The range runs from the 5th to the 95th bootstrap percentile across the stable-cohorts, damped-trend and revival scenarios. A full continuation of the 2012–2018 trend is reported separately as a stress scenario (`results/forecast_2036_summary.csv`, columns `wide_low` and `wide_high`).

Back-cast: fitted on 1998–2012 only, the damped-trend model predicts the 2018 wave within 2 percentage points for all four indicators. The real 2018 value lies inside its 90% interval in every case.

## Cross-check with other sources

| Indicator | WVS 2018 (this repo) | Other source | Agrees? |
|---|---|---|---|
| Believes in God | 95.9% | Pew Research Center 2017 (fieldwork 2015–16): more than nine in ten Romanians | Yes |
| Attends services monthly or more | 44.2% | Pew Research Center 2018 (34 European countries), as reported by Romania Insider: 50%, second only to Poland | Roughly; Pew is a few points higher |
| Has a denomination | 97.1% | Census 2021 (INS): about 1% atheist or no religion, but about 14% did not answer the religion question | Yes among those who answered |
| Overall religiosity | very high | Pew 2018, as reported by Romania Insider: Romania ranks first of 34 European countries on a religious-commitment index | Yes |

The census figure for Orthodox (about 73%) looks lower than the WVS figure mainly because about 14% of the population has no recorded religion in the 2021 census. According to Radio Free Europe, about 1 million of them were not interviewed and were counted from administrative databases, and about 1.7 million did not state a religion. Religion is self-declared and could not be filled in from other records. Very few Romanians actively declare no religion. The WVS is the better source for *trends*, because it asks the same questions in the same way across 20 years and records the year of birth, which the cohort analysis needs.

Sources: [Pew 2017, Religious beliefs](https://www.pewresearch.org/religion/2017/05/10/religious-beliefs/) · [Pew 2018, How do European countries differ in religious commitment?](https://www.pewresearch.org/short-reads/2018/12/05/how-do-european-countries-differ-in-religious-commitment/) · [Romania Insider, 7 Dec 2018](https://www.romania-insider.com/society/pew-research-romania-religious-country-europe) · [Irreligion in Romania (Wikipedia, citing INS census 2021)](https://en.wikipedia.org/wiki/Irreligion_in_Romania) · [Radio Free Europe Romania on the census religion data](https://romania.europalibera.org/a/religie-recensamant2022-romani-/32210549.html)

## Interpretation: what the theories from the lecture say

**Generational replacement is not enough (Voas & Chaves 2016).** In Britain secularization runs through generational replacement: each cohort starts lower and does not catch up. In Romania younger cohorts are also less religious, but the back-cast shows that replacement alone would have mispredicted 2018 for three of four indicators. What changed Romania's religiosity most was a **period effect** that hit all cohorts at once: the importance of God rose in every cohort between 1998 and 2005, then fell in every cohort after 2005.

**A post-communist revival, then a decline.** The 1998→2005 rise fits the post-communist revival in which adults became more religious. The lecture names this as the case where Stolz's (2020) generational model breaks down. The decline after 2005 is consistent with the existential-security argument (Norris & Inglehart 2004): Romania joined the EU in 2007 and became richer and safer. Our data cannot test this mechanism directly; it is a hypothesis, not a finding.

**Romania does not follow Stolz's sequence.** Stolz predicts that people first stop practising, then religion becomes less important, and only at the end do they stop belonging; this holds in only 32 of 98 countries (Brik 2026, working paper). In Romania the order is different. Between 2005 and 2018, importance fell by 9.2 percentage points, belonging by 2.5 and monthly attendance by only 1.7. Our 2036 forecast keeps that order: importance −11.6 pp, belonging −5.0, practice −2.3, belief in God ≈ 0.

**Belonging as a marker of the nation (Northmore-Ball & Evans 2016).** 97% name a denomination but only 44% attend monthly: Romania, like Ukraine in the lecture, shows *belonging without (much) practice*, the mirror image of Davie's (1994) "believing without belonging". If Orthodoxy works as a marker of being Romanian rather than of active faith, belonging should be the last thing to go. This is why we expect it to stay above 90%.

## Files

| File | What it is |
|---|---|
| `01_prepare_and_describe.R` | Loads the WVS data, selects Romania, recodes the indicators, and computes weighted shares by wave and by birth cohort |
| `02_forecast_and_backcast.R` | Cohort + period model, four scenarios for 2036, bootstrap ranges, back-cast of 2018 |
| `results/*.csv` | All tables |
| `results/figures/` | 01 shares by wave · 02 shares by cohort · 03 forecast for 2036 · 04 back-cast |
| `scenario.md` | One-page scenario for a general reader |
| `MY_FORECAST.md` | My own forecast, written after the analysis |
| `AI_log.md` | AI-use log |

## Data

- **World Values Survey Trend File 1981–2022, v4.1** (Stata version), from [worldvaluessurvey.org](https://www.worldvaluessurvey.org/WVSEVStrend.jsp). Romania has four waves: 1998, 2005, 2012 and 2018. The data file is not included in this repository; download it and put it in `data/`.
- **Eurostat EUROPOP2025**, dataset `proj_25np`, baseline projection: population of Romania on 1 January 2036 by single year of age. It is included as `data/eurostat_europop2025_RO_2036.csv`.

## Indicators

| Dimension | Variable | Coded as 1 |
|---|---|---|
| Believing (main) | F063 importance of God, 1–10 | 7–10 |
| Believing (extra) | F050 believe in God (not asked in WVS wave 5, 2005–2009) | Yes |
| Belonging | F025 religious denomination | any denomination (not 0 = none) |
| Practice | F028 attendance at religious services | more than once a week, once a week, once a month |

Negative codes (don't know, no answer, not asked) are treated as missing. All shares use the survey weight S017.

## Method

For each indicator a logistic model is fitted on respondents: birth year (cohort) + survey wave (period).

**Age, period, cohort, and the identification problem.** Age, period and cohort are linearly dependent (age = period − cohort), so all three cannot be estimated at once: any "generational" pattern could also be read as ageing or as a period shift. The model solves this with an explicit assumption: **there is no separate age effect**, i.e. people do not become more or less religious just because they grow older, once their birth cohort and the survey year are taken into account. Cohort enters as a linear birth-year slope, period as one effect per wave. Cohorts are defined by birth year, not by generation labels ("boomers", "millennials"), which are arbitrary.

What if the assumption is wrong? If people become more religious as they age (a common life-course pattern), part of what the model reads as "younger cohorts are less religious" is really "younger people are less religious *for now*". The cohort decline would then be overstated, and the 2036 forecast would be too low. The upper ends of the ranges and the revival scenario partly cover this case. The forecast combines the model with Eurostat's projected age structure of adults in 2036. Four scenarios:

1. **Stable cohorts**: each cohort keeps its 2018 level; change comes only from generational replacement.
2. **Damped trend**: the 2012–2018 period change continues but weakens by 10% a year (φ = 0.9).
3. **Full trend**: the 2012–2018 period change continues at full speed (stress scenario).
4. **Revival**: the period level returns to the most religious wave after 1998.

Uncertainty comes from 200 bootstrap samples, with respondents resampled within each wave. The back-cast refits everything without the 2018 wave and predicts 2018 for the people actually surveyed that year.

## How to run

```r
setwd("path/to/this/repository")
# install.packages(c("haven", "dplyr", "tidyr", "ggplot2", "readr"))
source("02_forecast_and_backcast.R")   # runs 01_ automatically if needed
```

## Limitations

- No age effect is assumed (see "Age, period, cohort" above); with four waves over 20 years, age and cohort cannot be fully separated.
- The data end in 2018; COVID-19 and later events are not captured.
- People born after 2000 make up about a quarter of adults in 2036 but are not yet in the data, so their level is extrapolated from the birth-year slope.
- With four waves, the period trend rests on few points; the back-cast cannot tell the damped trend from the full trend over a 6-year horizon.
- Emigration is not modelled.
