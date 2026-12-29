# Peatland Restoration Agency Designation and Air Pollution in Indonesia

Difference-in-differences and forecasting analysis of the 2016 Peatland Restoration Agency (BRG) designation and provincial PM2.5 in Indonesia, using a monthly province panel for 2010–2019.

**The 2016 Peatland Restoration Priority Designation and Provincial Air Pollution in Indonesia: Difference-in-Differences and Forecasting Evidence (2010–2019)**

## Project Overview

This repository contains the data, the forecasting notebook, and the final paper for a study of whether the 2016 designation of priority peatland provinces under the Peatland Restoration Agency (BRG) is associated with lower air pollution.

The study uses a monthly panel of 33 provinces from 2010 to 2019 (3,960 observations). It combines satellite-based PM2.5, ERA5-Land weather data, and MODIS fire detections. It has two parts:

1. **Policy evaluation.** A difference-in-differences (DiD) model compares the seven provinces assigned to BRG (called "priority provinces" in this study) with the other 26 provinces before and after 2016.
2. **Forecasting.** Random forest and XGBoost forecast next month's PM2.5 and are compared with simple baselines (seasonal naive and persistence).

**Key Findings:**
- After 2016, PM2.5 in priority provinces fell by 3.39 µg/m³ more than in other provinces (wild-bootstrap p = 0.008). The result is not significant once errors are allowed to correlate across provinces (Driscoll–Kraay p = 0.25).
- Several checks warn against a causal reading: a fake policy date in 2013 gives a significant positive result, trends before 2016 are not parallel, and the estimate disappears when the high-pollution years 2014 and 2015 are dropped. The result is consistent with a return to normal after the 2014–2015 surge. It is not a proven policy effect.
- The relative fall is larger in dry months (−5.49 vs −1.02 µg/m³ in wet months), but priority provinces also rose more in dry months before the policy, so this difference is not credited to the policy.
- Random forest cuts forecast error by 19% against the seasonal baseline (MAE 3.04 µg/m³, R² = 0.61). The gain is not significant at the 5% level (Diebold–Mariano p = 0.051), and the model underestimates smoke peaks. The forecasts are a benchmark on past data, not a tool for daily use.

## Methodology

* **Policy evaluation:** two-way fixed effects DiD (province and month-year fixed effects), event study, placebo test, wild cluster bootstrap, randomization inference, Driscoll–Kraay standard errors, and a sensitivity analysis for parallel-trend violations (HonestDiD)
* **Seasonal split:** policy effect in dry vs wet months (dry month = rainfall below the province median of 2010–2015)
* **Forecasting:** random forest and XGBoost for next-month PM2.5; train 2011–2016, tune on 2017, test 2018–2019
* **Benchmarks:** seasonal naive and persistence; accuracy compared with the Diebold–Mariano test, plus a rolling-origin check
* **Interpretation:** the DiD results are described as associations, and feature importance reflects predictive patterns, not causes

## Data Sources

| Variable | Source |
|---|---|
| PM2.5 | Washington University in St. Louis, V6.GL.02 (satellite-based, provincial mean) |
| Temperature, rainfall, wind | ERA5-Land reanalysis |
| Fire detections | MODIS active fire data (NASA FIRMS) |
| Province boundaries | FAO GAUL |
| Priority provinces | Presidential Regulation No. 1 of 2016 |

## Repository Structure

```
├── Data/        # Master_Panel_Data.xlsx: monthly province panel, 2010–2019 (3,960 rows, 25 columns)
├── Code/        # analisis_lengkap.do: Stata do-file for DiD, event study, and robustness checks
├── Notebook/    # Prediksi_PM25.ipynb: forecasting models, baselines, and evaluation (reads ../Data/)
├── Paper/       # Final paper (PDF)
└── README.md
```

## How to Run

**Stata (DiD and robustness):** in Stata, `cd` to the repository root and run `do Code/analisis_lengkap.do`. It needs `reghdfe`, `outreg2`, `coefplot`, `boottest`, `xtscc`, `xtcd2`, and `honestdid` (installed automatically from SSC if missing; internet needed). Results are written to a new `hasil/` folder.

**Python (forecasting):**

Open `Notebook/Prediksi_PM25.ipynb` from inside the `Notebook/` folder so that the relative path to `../Data/Master_Panel_Data.xlsx` works. The notebook needs Python 3 with `pandas`, `numpy`, `scipy`, `scikit-learn`, `xgboost`, `matplotlib`, and `openpyxl`.

## Interactive Dashboard

An interactive dashboard with the data, DiD results, and forecasts is available at https://finalterm-dske.vercel.app

## Main References

* Cameron, A. C., Gelbach, J. B., & Miller, D. L. (2008). Bootstrap-based improvements for inference with clustered errors. *Review of Economics and Statistics*, 90(3), 414–427.
* Bertrand, M., Duflo, E., & Mullainathan, S. (2004). How much should we trust differences-in-differences estimates? *Quarterly Journal of Economics*, 119(1), 249–275.
* Breiman, L. (2001). Random forests. *Machine Learning*, 45(1), 5–32.
* Chen, T., & Guestrin, C. (2016). XGBoost: A scalable tree boosting system. *Proceedings of KDD*.
* Bergmeir, C., & Benítez, J. M. (2012). On the use of cross-validation for time series predictor evaluation. *Information Sciences*, 191, 192–213.

The full reference list is in the paper.

## Authors

Kornelius Hasiholan Pardosi, Nathaniel Toga Siringo Ringo, Samuel Levi, William Philip Karnadi
Faculty of Economics and Business, University of Indonesia
