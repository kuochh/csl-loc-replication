# Replication package: "Compulsory Schooling and Locus of Control: Evidence from China"

Author: Chia-Hung Kuo. The paper is `csl-loc.pdf` in this folder.

## Overview

This package reproduces every number, table and figure of the paper from the original survey and
census microdata. Estimation is in Stata, in one program per part of the paper (data, descriptive
statistics, main results, robustness, mechanisms, heterogeneity). `python/descriptives.py` computes
two descriptive tables and q-values, and `python/paper_tables.py` turns the result tables into the
numbers, LaTeX tables and figure data used by the paper.

* Software: Stata/MP 17 with the user-written packages `boottest` (version 4.5.5 used) and
  `summclust` (version 4.210 used); Python 3 (3.9.6 used) with `pandas` (2.3.3), `numpy` (2.0.2)
  and `statsmodels` (0.14.6).
* Run time: about 2 to 2.5 hours on a 2-core Stata/MP licence (estimate; per program in the table
  under [Programs](#programs)). About 90 minutes of it is the placebo simulation in
  `do/04_robustness.do`; the data construction takes about a minute.
* All inference uses fixed seeds (20261215), so a run reproduces the published results exactly.

The microdata are not included (see [Data availability](#data-availability)). `output/` contains
only aggregate results.

## Data availability

The data are distributed by their owners to registered users; they cannot be redistributed. Put the
files below under `raw/` with exactly these names. The code reads them and never writes into `raw/`.

### China Family Panel Studies (CFPS)

Institute of Social Science Survey, Peking University. Available free of charge to registered users
from the CFPS data portal of Peking University. Cite CFPS as required by its user agreement.

| file | content | variables used |
|---|---|---|
| `raw/cfps2010/cfps2010adult_202008.dta` | 2010 adult questionnaire | the ten locus-of-control statements (`qn501`-`qn507`, `qm704`, `qm705`, `qm707`), the other statements of the M7 block (`qm701`-`qm703`), reasons for "don't know" (`qn5081`-`qn5087`, `qm7084`, `qm7085`, `qm7087`), other question blocks (`qm401`-`qm404`, `qm501`-`qm510`, `qk801`-`qk804`, `qn4`), province, county and hukou at birth, age 3 and age 12 (`qa102*`, `qa301*`, `qa302`, `qa401*`, `qa402`, `qa3`, `qa4`), current hukou and residence (`qa2`, `qa201acode`, `provcd`, `countyid`), parents' education and Party membership (`feduc`, `meduc`, `fparty`, `mparty`), parents' absence (`qa303`, `qa304`, `qa403`, `qa404`), siblings (`qb1`, `qb302_a_*`, `qb303b_a_*`), age (`qa1age`), test scores (`wordtest`, `mathtest`), interviewer ratings (`qz*`), years of schooling (`cfps2010eduy_best`) |
| `raw/cfps2010/cfps2010famconf_202008.dta` | 2010 household roster | `pid provcd tb2_a_p birthy_best tb1m_a_p tb6_a_p` |
| `raw/cfps2016/cfps2016crossyearid_201807.dta` | cross-year individual file | `birthy birthm gender ethnicity indsurvey10 cfps2010edu_best cfps2010eduy cfps2012edu cfps2012eduy cfps2014edu cfps2014eduy cfps2016edu cfps2016eduy urban10 migrant10 jobstatus_10 income_10` |
| `raw/cfps2018/cfps2018person_201911.dta` | 2018 individual file | `cfps2018edu cfps2018eduy` |

The suffix of each file name is the release date of the CFPS file.

### IPUMS-International: China census samples

Minnesota Population Center, IPUMS-International. Free after registration; extracts are made on
the IPUMS-International website. Cite IPUMS-International and acknowledge the National Bureau of
Statistics of China, as IPUMS requires. Save each sample as a Stata file:

| file | sample | variables used | observations in the author's extract |
|---|---|---|---|
| `raw/ipums/ipumsi_00004.dta` | China 1990 census | `age educcn geo1_cn1990 geo2_cn1990` | 11,835,947 |
| `raw/ipums/ipumsi_00005.dta` | China 2000 census | `age educcn bplcn` | 11,804,344 |

The file names are the extract numbers of the author's IPUMS account; rename your extracts to these
names. The extracts were made in January 2021. "Without completed junior high" is `educcn < 23`.

### Year the 1986 Compulsory Education Law took effect in each province

Typed into `do/01_data.do` (variable `cutoff`, block "Individual file"), from an article in *China Economic
Quarterly* cited there. No other province-level input is read.

## Instructions

```
cd /path/to/replication
stata-mp -b do do/00_install.do                  # once: installs boottest and summclust
stata-mp -b do run_all.do                        # everything (about 2 to 2.5 hours)
```

* Start Stata in this folder: `do/00_setup.do` takes the package root from the working directory
  (or from `global root`, if it is set before a program runs) and derives every path from it.
* `run_all.do` calls Python as `python3`. To use another interpreter:
  `stata-mp -b do run_all.do full /path/to/python`.
* `stata-mp -b do run_all.do quick` is a test run (99 bootstrap replications, 20 placebo draws,
  tables to `output/quick/tables/`, no Python steps); it checks that the code and the data run
  through, in a fraction of the time of the full run.
* A single program can be re-run once `do/01_data.do` has run, e.g.
  `stata-mp -b do do/03_main_results.do`. `do/04_robustness.do` also reads `res_x21.csv`, written by
  `do/03_main_results.do`; the Python steps need the Stata steps.
* Each Stata program is divided into blocks, one per table or group of tables, headed
  `*=== <paper section>: <topic> ===` with a comment naming the tables it produces. Every block starts
  from the data it needs, so a block can be read on its own.
* Every program writes one log to `log/` (`log/01_data.log` etc.); derived individual-level files go
  to `data/`.

## Coding of the locus-of-control statements

The ten statements are stored as worded, in the **agreement direction**, for both scales:
1 strongly disagree, 2 disagree, 3 neither (not read out), 4 agree, 5 strongly agree; "don't know"
is missing (`do/01_data.do`, block "CFPS 2010 adult questionnaire").

* External locus of control (`ext_m3`): agreement with the five statements that success depends on
  family background, connections and luck. Internal locus of control (`int_m3`): agreement with the
  five statements that success depends on effort, education, talent, hard work and ability.
* A scale score is the mean of the answered statements if at least three of the five were answered
  (`ext_m3_raw`, `int_m3_raw`, 1-5), standardised in the sample (`ext_m3`, `int_m3`). Variants
  requiring four or five answers: `ext_m4`, `ext_m5`, `int_m4`, `int_m5`. Statement-level
  outcomes: `i_<statement>`.
* Acquiescence = internal + external; net position = (internal - external)/2
  (`do/05_mechanisms.do`, block "equal-loading decomposition").
* Imputed scores for respondents without a scale score (`do/05_mechanisms.do`, block "respondents
  without a scale score"): `m050`,
  `m025`, `p025`, `p050` = 0.5 or 0.25 SD below or above the mean agreement of those who answered.

## Programs

Run in this order by `run_all.do`. All result tables are in `output/tables/`. Run times are estimates
for the full run on a 2-core Stata/MP licence.

| program | paper | what it does | reads | writes | run time |
|---|---|---|---|---|---|
| `do/00_setup.do` | - | paths, seeds, bootstrap settings; controls, fixed effects and outcome lists of the main specification; wild bootstrap and posting programs. Included by every program | - | - | - |
| `do/00_install.do` | - | installs `boottest` and `summclust` (run once) | - | `log/00_install.log` | - |
| `do/01_data.do` | - | province-level Intensity (1990 and 2000 censuses); CFPS 2010 adult file (statements, family background, places and hukou, tests, interviewer ratings); schooling in 2018; merge, schooling outcomes, school-entry year, year the law took effect, law exposure, sample window; estimation sample (16,248), scales, "don't know" counts, controls, exposure to the 1993 drive x Intensity | `raw/ipums/*`, `raw/cfps2010/cfps2010adult_202008.dta`, `raw/cfps2016/*`, `raw/cfps2018/*` | `data/intensity_1990.dta`, `intensity_2000.dta`, `intensity_1993.dta`, `2010.dta`, `2018.dta`, `merged.dta`, `analysis.dta` | 1 min |
| `do/02_descriptives.do` | Section 2, Section 3 (Intensity), Appendix A | Intensity by province; summary statistics; means by exposure group; Cronbach's alpha and the correlation of the scales | `data/analysis.dta` | `intensity1993_by_province.csv`, `desc_x13_summary.csv`, `desc_x34_bycohort.csv`, `res_x44_a.csv` | < 1 min |
| `do/03_main_results.do` | Section 1.1, Section 4 | 1.1: law exposure and 1993-drive exposure, each times the same Intensity, alone and together. 4: first stage and reduced form, specification ladder (C1-C4), placebo start year 1984, both Intensity measures; OLS and 2SLS (wild bootstrap, Anderson-Rubin) for test scores, scales and "don't know" answers | `data/analysis.dta` | `res_x38.csv`, `res_x21.csv`, `res_x23_iv.csv`, `res_x26_ols.csv`, `res_x45.csv` | 15 min |
| `do/04_robustness.do` | Section 6 and Appendix Tables A8, A10, A11 | 6.1: 1,000 random reassignments of Intensity across provinces; effective number of clusters and leverage; p-values with province x birth-year clustering. 6.3: placebo start years 1980-1985, among unexposed cohorts and together with the actual exposure. 6.4: predetermined characteristics as outcomes. 6.5: birth-year windows; other exposure definitions, scale thresholds, control sets, leave one province out, siblings. 6.6: household roster (completing the adult questionnaire, living at home) | `data/analysis.dta`, `data/intensity_1993.dta`, `res_x21.csv`, `raw/cfps2010/*` | `res_x33.csv`, `res_x33_ri.csv`, `res_x33_draws.csv`, `res_x44_f.csv`, `res_x44_e.csv`, `res_x39.csv`, `res_x41.csv`, `res_x24.csv`, `res_x28.csv`, `res_x34_c1.csv`, `res_x34_c3.csv`, `res_x34_c4.csv`, `res_x34_c5.csv`, `res_x34_c6.csv`, `res_x34_c7.csv`, `res_x44_d.csv` | 1 h 50 min (simulation about 90 min) |
| `do/05_mechanisms.do` | Section 5 and Appendix Tables A4-A7 | 5.1: "don't know" in other question blocks; reasons for "don't know". 5.2: number of statements given each answer; equal-loading decomposition into acquiescence and net position. 5.3: interviewer-rated comprehension. Appendix: each statement as an outcome; assumed scores for respondents without a scale score | `data/analysis.dta`, `raw/cfps2010/cfps2010adult_202008.dta` | `res_x44_b.csv`, `res_x44_b2.csv`, `res_x34_d4.csv`, `res_x30.csv`, `res_x42.csv`, `res_x34_d1.csv`, `res_x34_d3.csv` | 5 min |
| `do/06_heterogeneity.do` | Section 7 and Appendix Table A12 | first stage by hukou at 12 and sex; main specification by hukou at 12; women and men in the farm-hukou sample; situation in 2010, and the same excluding respondents still in school and with province-specific trends | `data/analysis.dta` | `res_x27.csv`, `res_x31.csv`, `res_x34_b2.csv`, `res_x34_d5.csv`, `res_x43.csv` | 10 min |
| `python/descriptives.py` | Tables 5, 7, A4 | agreement with each statement by exposure group; agreement by years of schooling; Benjamini-Hochberg q-values for the statement-level estimates | `data/analysis.dta`, `res_x34_d1.csv` | `desc_x25_baseline.csv`, `desc_x29_acq_by_edu.csv`, `res_x34_d1_q.csv` | seconds |
| `python/paper_tables.py` | all | every number (`numbers.tex`), table and figure input of the paper | `output/tables/*.csv` | `output/paper/numbers.tex`, `numbers_map.csv`, `tables/*.tex`, `fig_*.csv` | seconds |

## Tables and figures

Generated tables are in `output/paper/tables/` (LaTeX), every number quoted in the text in
`output/paper/numbers.tex`. Figures are drawn by pgfplots in the LaTeX source from the CSV files
listed.

| paper | content | LaTeX file | result tables | programs |
|---|---|---|---|---|
| Table 1 | completed junior high and two definitions of exposure | `t_starts.tex` | `res_x38`, `res_x21` | `03_main_results` |
| Table 2 | summary statistics | `t_summary.tex` | `desc_x13_summary`, `desc_x34_bycohort` | `02_descriptives` |
| Table 3 | first stage | `t_first.tex` | `res_x21`, `intensity1993_by_province` | `03_main_results`, `02_descriptives` |
| Table 4 | OLS, reduced form and 2SLS | `t_main.tex` | `res_x21`, `res_x23_iv`, `res_x26_ols`, `res_x45` | `03_main_results` |
| Table 5 | agreement before and after the policy | `t_baseline.tex` | `desc_x25_baseline` | `descriptives.py` |
| Table 6 | whether people answer | `t_answer.tex` | `res_x21`, `res_x44_b2`, `res_x44_b` | `03_main_results`, `05_mechanisms` (5.1) |
| Table 7 | schooling and agreement, unexposed cohorts | `t_acqedu.tex` | `desc_x29_acq_by_edu` | `descriptives.py` |
| Table 8 | where the answers moved | `t_options.tex` | `res_x34_d4` | `05_mechanisms` (5.2) |
| Table 9 | placebo-Intensity rejection rates | `t_sim.tex` | `res_x33` | `04_robustness` (6.1) |
| Table 10 | three ways of computing p-values | `t_pvalues.tex` | `res_x44_f` | `04_robustness` (6.1) |
| Table 11 | cohort trends | `t_trends.tex` | `res_x21` | `03_main_results` |
| Table 12 | placebo start years with actual exposure | `t_placebo.tex` | `res_x41`, `res_x21` | `04_robustness` (6.3), `03_main_results` |
| Table 13 | predetermined characteristics | `t_balance.tex` | `res_x24` | `04_robustness` (6.4) |
| Table 14 | who is in the sample | `t_sample.tex` | `res_x44_d`, `res_x34_c7` | `04_robustness` (6.6) |
| Table 15 | first stage by hukou at 12 | `t_hukou.tex` | `res_x31`, `res_x27` | `06_heterogeneity` |
| Table 16 | women and men, farm-hukou sample | `t_gender.tex` | `res_x34_b2` | `06_heterogeneity` |
| Table A1 | the ten statements | written in the LaTeX source | - | - |
| Table A2 | descriptive statistics | `t_descfull.tex` | `desc_x13_summary` | `02_descriptives` |
| Table A3 | means by exposure group | `t_bycohort.tex` | `desc_x34_bycohort` | `02_descriptives` |
| Table A4 | effects on individual statements | `t_items_eff.tex` | `res_x34_d1`, `res_x34_d1_q` | `05_mechanisms`, `descriptives.py` |
| Table A5 | interviewer-rated comprehension | `t_comp.tex` | `res_x42` | `05_mechanisms` (5.3) |
| Table A6 | equal-loading decomposition | `t_decomp.tex` | `res_x30` | `05_mechanisms` (5.2) |
| Table A7 | imputing assumed scores | `t_impute.tex` | `res_x34_d3`, `res_x21` | `05_mechanisms`, `03_main_results` |
| Table A8 | sample windows | `t_windows.tex` | `res_x28`, `res_x21` | `04_robustness` (6.5), `03_main_results` |
| Table A9 | two start dates by two Intensity measures, all outcomes | `t_startsall.tex` | `res_x38` | `03_main_results` (1.1) |
| Table A10 | other definitions, controls and samples | `t_other.tex` | `res_x21`, `res_x34_c1`, `res_x34_c4`, `res_x34_c5`, `res_x34_c6` | `03_main_results`, `04_robustness` (6.5) |
| Table A11 | placebo Intensity: randomization inference | `t_ri.tex` | `res_x33_ri`, `res_x21` | `04_robustness` (6.1), `03_main_results` |
| Table A12 | situation in 2010, farm-hukou sample | `t_postschool.tex` | `res_x34_d5` (table), `res_x43` (statements in the note) | `06_heterogeneity` |
| Figure 1 | exposure by birth cohort; Intensity by province | `fig_exposure.csv`, `fig_intensity.csv` | `intensity1993_by_province` (exposure is a formula in `paper_tables.py`) | `02_descriptives` |
| Figure 2 | 1,000 placebo-Intensity coefficients and the actual one, nine outcomes | `fig_placebo.csv` | `res_x33_draws`, `res_x33_ri` | `04_robustness` (6.1) |

Numbers quoted only in the text come from the same result tables and also from `res_x39`
(placebo start years without the actual exposure, `04_robustness`, 6.3), `res_x44_a` (reliability,
`02_descriptives`), `res_x44_e` (effective number of clusters, `04_robustness`, 6.1), `res_x34_c3`
(scale thresholds, `04_robustness`, 6.5) and `res_x34_c5` (leave one province out, `04_robustness`,
6.5). The note to Table A12 (province-specific trends; excluding respondents still in school) refers
to `res_x43` (`06_heterogeneity`), which `paper_tables.py` does not read.

## Output and confidentiality

`output/tables/*.csv` and `output/paper/` contain only aggregate results: regression coefficients,
standard errors, p-values, confidence limits and sample sizes; means, shares and counts by group,
cohort or province; province-level Intensity values; the coefficients of the placebo draws. No file
in `output/` contains individual-level records. Everything individual-level stays in `raw/` and
`data/`, which are not distributed.

## Contact

Chia-Hung Kuo, kuo.chiahung@icloud.com, https://kuochh.github.io

## Status

This project is complete and archived (December 2026). No further updates are planned.
