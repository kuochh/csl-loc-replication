* 04_robustness.do - robustness checks of Section 6 and the appendix tables that supplement it.
*   6.1 Inference with 25 provinces   placebo-Intensity simulation; clustering comparison and
*                                     effective number of clusters
*   6.2 Cohort trends                 (Table 11 comes from res_x21.csv, 03_main_results.do)
*   6.3 Placebo start years           without and with the actual exposure
*   6.4 Predetermined characteristics
*   6.5 Sample windows, start dates and other definitions   (start dates: res_x38.csv,
*                                     03_main_results.do)
*   6.6 Who is in the sample          household rosters
*   Reads   data/analysis.dta, data/intensity_1993.dta, output/tables/res_x21.csv (03_main_results.do),
*           raw/cfps2010/cfps2010adult_202008.dta, raw/cfps2010/cfps2010famconf_202008.dta
*   Writes  output/tables/res_x33.csv, res_x33_ri.csv, res_x33_draws.csv, res_x44_e.csv,
*           res_x44_f.csv, res_x39.csv, res_x41.csv, res_x24.csv, res_x28.csv, res_x34_c1.csv,
*           res_x34_c3.csv, res_x34_c4.csv, res_x34_c5.csv, res_x34_c6.csv, res_x34_c7.csv,
*           res_x44_d.csv
*   Log     log/04_robustness.log
* Paper: Tables 9, 10, 12, 13, 14; Figure 2; Appendix Tables A8, A10, A11; text of Section 6.
* Each block starts from the data it needs and is self-contained. Every wild bootstrap call sets its
* own seed; the placebo simulation sets the seed before its first draw.
* Run time: about 1 hour 50 minutes (full run), of which about 90 minutes is the placebo simulation.
include "do/00_setup.do"
cap log close
log using "$logd/04_robustness.log", replace text

*===================================================================================================
*=== 6.1 Inference with 25 provinces: placebo-Intensity simulation ===
* Produces Table 9 (rejection rates), Figure 2 (placebo coefficients) and Appendix Table A11
* (randomization inference).
* The 25 provincial values of intensity1993 are randomly reassigned across provinces ($PLACEBO_DRAWS
* draws) and the main specification (C2) is re-estimated with exposure x placebo Intensity. Per draw
* and outcome: coefficient, t, p with province x birth-year clustering, p with province clustering,
* and the wild cluster bootstrap p (999 replications) for five outcomes.
*   Writes  output/tables/res_x33.csv         share of draws with p < 0.05 / 0.10 under each method
*           output/tables/res_x33_ri.csv      actual coefficient, SD of the placebo coefficients,
*                                             randomization-inference p-values
*           output/tables/res_x33_draws.csv   every draw
* Run time: about 90 minutes.
*===================================================================================================
use "$data/analysis.dta", clear

keep if ok_s3==1
local YB ext_m3 int_m3 n_dk dedu9 wordtest
local YA dedu9 eduy wordtest mathtest n_dk has_ext_m3 has_int_m3 ext_m3 int_m3
* actual estimates
tempname A
postfile `A' str12 y double(b_obs t_obs p_obs) using "$data/res_x33_obs.dta", replace
foreach y of local YA {
    qui regress `y' camp_i93 $CTL $FE2, vce(cluster prov)
    post `A' ("`y'") (_b[camp_i93]) (_b[camp_i93]/_se[camp_i93]) (2*ttail(e(N_clust)-1, abs(_b[camp_i93]/_se[camp_i93])))
}
postclose `A'
* province-level vector
preserve
keep prov intensity1993
bysort prov: keep if _n==1
assert _N==25
sort prov
gen int pidx = _n
tempfile pv
save `pv'
mkmat intensity1993, matrix(IV)
restore
merge m:1 prov using `pv', keepusing(pidx) assert(match) nogenerate
local R = $PLACEBO_DRAWS
set seed 20261215
tempname H
postfile `H' int draw str12 y double(b t p_pc p_p p_w) using "$data/res_x33_draws.dta", replace
gen double pint = .
gen double cip = .
forvalues r = 1/`R' {
    mata: st_matrix("PERM", st_matrix("IV")[jumble(1::25)])
    qui replace pint = PERM[pidx, 1]
    qui replace cip = camp*pint
    foreach y of local YA {
        qui regress `y' cip $CTL $FE2, vce(cluster cluster)
        local ppc = 2*ttail(e(N_clust)-1, abs(_b[cip]/_se[cip]))
        qui regress `y' cip $CTL $FE2, vce(cluster prov)
        local b = _b[cip]
        local t = _b[cip]/_se[cip]
        local pp = 2*ttail(e(N_clust)-1, abs(`t'))
        local pw = .
        if strpos(" `YB' ", " `y' ") {
            cap boottest cip, reps(`=min(999, $REPS)') seed(`=20261215+`r'') weight(rademacher) nograph noci
            local pw = cond(_rc, ., r(p))
        }
        post `H' (`r') ("`y'") (`b') (`t') (`ppc') (`pp') (`pw')
    }
    if mod(`r', 50)==0 di as txt "  draw `r' done  $S_TIME"
}
postclose `H'
use "$data/res_x33_draws.dta", clear
assert _N==9*`R'
export delimited using "$tab/res_x33_draws.csv", replace
merge m:1 y using "$data/res_x33_obs.dta", assert(match) nogenerate
foreach m in pc p w {
    gen byte r05_`m' = p_`m'<0.05 if p_`m'<.
    gen byte r10_`m' = p_`m'<0.10 if p_`m'<.
}
gen byte ge_b = abs(b)>=abs(b_obs)
gen byte ge_t = abs(t)>=abs(t_obs)
preserve
collapse (mean) r05_pc r05_p r05_w r10_pc r10_p r10_w (count) n=draw nw=p_w, by(y)
list, noobs
export delimited using "$tab/res_x33.csv", replace
restore
collapse (first) b_obs t_obs p_obs (mean) ri_p_b=ge_b ri_p_t=ge_t (sd) sd_placebo=b (count) R=draw, by(y)
list, noobs
export delimited using "$tab/res_x33_ri.csv", replace

*===================================================================================================
*=== 6.1 Inference with 25 provinces: clustering ===
* Produces Table 10 (three ways of computing p-values) and the effective number of clusters and cluster
* leverage in the text of Section 6.1.
*   - p-values with standard errors clustered by province x birth year (718 clusters) and by province
*     (25 clusters), nine outcomes, baseline specification, next to the wild bootstrap p of res_x21.csv
*   - effective number of clusters G*(0) and cluster leverage (summclust), baseline specification,
*     for completed junior high, "don't know" answers and the external scale
*   Reads   output/tables/res_x21.csv (03_main_results.do)
*   Writes  output/tables/res_x44_f.csv, res_x44_e.csv
*===================================================================================================
use "$data/analysis.dta", clear
CHECKMAIN

*---------------- p-values with province x birth-year clustering, C2, nine outcomes ----------------
tempname HF
postfile `HF' str16 y double(b se_prov p_prov G_prov se_pb p_pb G_pb N) using "$data/res_x44_f_raw.dta", replace
egen long pc = group(prov birthy) if ok_s3==1
foreach y of global Y9 {
    qui regress `y' camp_i93 $CTL $FE2 if ok_s3==1, vce(cluster prov)
    local b = _b[camp_i93]
    local se1 = _se[camp_i93]
    local G1 = e(N_clust)
    local p1 = 2*ttail(`G1'-1, abs(`b'/`se1'))
    local N = e(N)
    qui regress `y' camp_i93 $CTL $FE2 if ok_s3==1, vce(cluster pc)
    assert abs(_b[camp_i93] - `b') < 1e-10
    assert e(N)==`N'
    local se2 = _se[camp_i93]
    local G2 = e(N_clust)
    local p2 = 2*ttail(`G2'-1, abs(`b'/`se2'))
    post `HF' ("`y'") (`b') (`se1') (`p1') (`G1') (`se2') (`p2') (`G2') (`N')
    di as txt "  (f) `y': b " %8.4f `b' "  se prov " %7.4f `se1' " (G=`G1')  se prov x birthy " %7.4f `se2' " (G=`G2')"
}
postclose `HF'

*---------------- effective number of clusters, cluster leverage (summclust), C2 ----------------
* summclust is a stand-alone command: same model as the C2 regression, province fixed effects
* partialled out (absorb; nested in the clusters), the other fixed effects as dummies (fevar;
* region x birth year spans birth year). The coefficient is checked against regress.
egen long regby = group(region birthy)
tempname HE
postfile `HE' str16 y double(b se_cv1 se_cv3 p_cv3 gstar0 lev_max lev_max_prov plev_max plev_max_prov N G) ///
    using "$data/res_x44_e.dta", replace
foreach y in dedu9 n_dk ext_m3 {
    qui regress `y' camp_i93 $CTL $FE2 if ok_s3==1, vce(cluster prov)
    local b = _b[camp_i93]
    local se = _se[camp_i93]
    local N = e(N)
    preserve
    qui keep if e(sample)
    summclust `y' camp_i93 gender minor farmage12 hh_sibling hh_faway hh_maway hh_firstborn hh_fcpc hh_mcpc, ///
        cluster(prov) absorb(prov) fevar(regby birthq fedu_c medu_c) gstar table nograph
    * summclust returns its statistics as local macros, rounded to 7 significant digits (strofreal)
    local beta `r(beta)'
    local cv1 `r(cv1se)'
    local cv3 `r(cv3se)'
    local cv3p `r(cv3p)'
    local g0 `r(gstarzero)'
    di as txt "  (e) `y': regress b " %9.6f `b' " se " %9.6f `se' "   summclust b `beta'  CV1 `cv1'  CV3 `cv3'  G*(0) `g0'"
    assert abs(`beta' - `b') < 5e-6
    assert `g0'<.
    matrix LV = r(lever)
    matrix PL = r(partlev)
    qui levelsof prov, local(provs)
    local G : word count `provs'
    assert rowsof(LV)==`G'
    local lmax = -1
    local pmax = -1
    local i = 0
    foreach p of local provs {
        local ++i
        if LV[`i',1]>`lmax' {
            local lmax = LV[`i',1]
            local lprov = `p'
        }
        if PL[`i',1]>`pmax' {
            local pmax = PL[`i',1]
            local pprov = `p'
        }
    }
    restore
    post `HE' ("`y'") (`beta') (`cv1') (`cv3') (`cv3p') (`g0') (`lmax') (`lprov') (`pmax') (`pprov') (`N') (`G')
}
postclose `HE'

*---------------- export ----------------
use "$data/res_x44_e.dta", clear
assert _N==3
export delimited using "$tab/res_x44_e.csv", replace
list, noobs abbreviate(12) sep(0)
* add the province-clustered wild p of the main estimates (res_x21.csv, intensity1993, C2)
import delimited using "$tab/res_x21.csv", clear varnames(1) stringcols(1 2 3)
keep if ver=="i93" & col=="C2"
assert _N==9
keep y b se p wp
rename (b se p wp) (b_x21 se_x21 p_x21 wp_x21)
tempfile x21
save `x21'
use "$data/res_x44_f_raw.dta", clear
merge 1:1 y using `x21'
assert _merge==3
drop _merge
assert abs(b - b_x21) < 1e-6
assert abs(se_prov - se_x21) < 1e-6
assert abs(p_prov - p_x21) < 1e-6
rename wp_x21 wp_prov
drop b_x21 se_x21 p_x21
order y b se_prov p_prov wp_prov G_prov se_pb p_pb G_pb N
assert _N==9
export delimited using "$tab/res_x44_f.csv", replace
list, noobs abbreviate(12) sep(0)

*===================================================================================================
*=== 6.3 Placebo start years among unexposed cohorts ===
* Produces the numbers on placebo start years without the actual exposure in the text of Section 6.3.
* Placebo start years 1980-1985 among cohorts with camp = 0 (born 1964-1977): placebo exposure =
* share of ages 7-15 falling in the placebo year or later, times intensity1993 (iver i93) or
* intensity (iver i90). Baseline controls and fixed effects, nine outcomes, province clustering,
* wild cluster bootstrap.
*   Writes  output/tables/res_x39.csv
*===================================================================================================
use "$data/analysis.dta", clear

gen double i90 = intensity
gen double i93 = intensity1993
qui count if ok_s3==1 & camp==0
assert r(N)==9425

tempname H
postfile `H' str16 y int year str4 iver double(b se p wp wlo whi N) using "$data/res_x39.dta", replace
forvalues P = 1980/1985 {
    gen double campp`P' = min(max(birthy + 15 - (`P'-1), 0), 9)/9
    tab birthy if ok_s3==1 & camp==0, su(campp`P')
    foreach v in 90 93 {
        gen double campp`P'_i`v' = campp`P'*i`v'
        foreach y of global Y9 {
            qui regress `y' campp`P'_i`v' $CTL $FE2 if ok_s3==1 & camp==0, vce(cluster prov)
            local z campp`P'_i`v'
            local b = _b[`z']
            local se = _se[`z']
            assert `se'>0 & `se'<.
            local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
            boottest `z', reps($REPS) seed($BSEED) weight(rademacher) nograph
            local wp = r(p)
            matrix CI = r(CI)
            local wlo = CI[1,1]
            local whi = CI[rowsof(CI),2]
            post `H' ("`y'") (`P') ("i`v'") (`b') (`se') (`p') (`wp') (`wlo') (`whi') (e(N))
            * checks against the placebo rows of res_x21.csv (start year 1984) and two other values
            if `P'==1984 & `v'==93 & "`y'"=="ext_m3" assert abs(`b' - (-0.130)) < 1e-3
            if `P'==1983 & `v'==93 & "`y'"=="dedu9"  assert abs(`b' - (-0.377)) < 1e-3
            if `P'==1985 & `v'==93 & "`y'"=="int_m3" assert abs(`b' - 0.948) < 1e-3
        }
    }
    di as txt "  done: `P'"
}
postclose `H'
use "$data/res_x39.dta", clear
assert _N==6*2*9
export delimited using "$tab/res_x39.csv", replace
list, noobs sep(9)

*===================================================================================================
*=== 6.3 Placebo start years with the actual exposure ===
* Produces Table 12.
* Placebo start years 1980-1985 on the full sample (born 1964-1992), each in one regression with the
* actual exposure: exposure computed as if the drive had started in year P, times intensity1993, and
* the actual exposure (start 1993) times intensity1993. Baseline controls and fixed effects, nine
* outcomes, province clustering, wild cluster bootstrap p; rho = correlation of the two regressors.
*   Writes  output/tables/res_x41.csv
*===================================================================================================
use "$data/analysis.dta", clear

gen double i93 = intensity1993
forvalues P = 1980/1985 {
    gen double st`P' = min(max(birthy + 15 - (`P'-1), 0), 9)/9
    gen double st`P'_i = st`P'*i93
}
gen double camp_i = camp*i93
assert camp_i == camp_i93 if ok_s3==1

tempname G
postfile `G' str16 y int year str6 term double(b se p wp N rho) using "$data/res_x41.dta", replace
forvalues P = 1980/1985 {
    qui corr st`P'_i camp_i if ok_s3==1
    local rho = r(rho)
    foreach y of global Y9 {
        qui regress `y' st`P'_i camp_i $CTL $FE2 if ok_s3==1, vce(cluster prov)
        foreach z in st`P'_i camp_i {
            local b = _b[`z']
            local se = _se[`z']
            assert `se'>0 & `se'<.
            local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
            boottest `z', reps($REPS) seed($BSEED) weight(rademacher) nograph
            local wp = r(p)
            local t = cond("`z'"=="camp_i", "actual", "fake")
            post `G' ("`y'") (`P') ("`t'") (`b') (`se') (`p') (`wp') (e(N)) (`rho')
        }
    }
    di as txt "  done: `P'  corr = " %5.3f `rho'
}
postclose `G'
use "$data/res_x41.dta", clear
assert _N==6*9*2
export delimited using "$tab/res_x41.csv", replace
list, noobs sep(18)

*===================================================================================================
*=== 6.4 Predetermined characteristics ===
* Produces Table 13 and the text of Section 6.4.
* Predetermined characteristics as outcomes: each characteristic on exposure x Intensity, sex and the
* fixed effects (the other controls are left out because they are the outcomes), specification
* ladder C1-C4, province clustering, wild cluster bootstrap.
*   Writes  output/tables/res_x24.csv
*===================================================================================================
use "$data/analysis.dta", clear

foreach p in f m {
    gen byte `p'edu_jh   = hh_`p'edu>=3 if !missing(hh_`p'edu)
    gen byte `p'edu_miss = missing(hh_`p'edu)
}
global BALY fedu_jh medu_jh fedu_miss medu_miss hh_fcpc hh_mcpc hh_sibling hh_firstborn farmage12 minor hh_faway hh_maway
tempname H
postfile `H' str16 y str4 col double(b se p wp wlo whi N) using "$data/res_x24.dta", replace
cap program drop POSTZ
program POSTZ
    args H y col z
    local b = _b[`z']
    local se = _se[`z']
    assert `se'>0 & `se'<.
    local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
    boottest `z', reps($REPS) seed($BSEED) weight(rademacher) nograph
    local wp = r(p)
    matrix CI = r(CI)
    post `H' ("`y'") ("`col'") (`b') (`se') (`p') (`wp') (CI[1,1]) (CI[rowsof(CI),2]) (e(N))
end
foreach y of global BALY {
    qui regress `y' camp_i93 gender $FE1 if ok_s3==1, vce(cluster prov)
    POSTZ `H' `y' C1 camp_i93
    qui regress `y' camp_i93 gender $FE2 if ok_s3==1, vce(cluster prov)
    POSTZ `H' `y' C2 camp_i93
    qui regress `y' camp_i93 tr_i93 gender $FE2 if ok_s3==1, vce(cluster prov)
    POSTZ `H' `y' C3 camp_i93
    qui regress `y' camp_i93 gender $FE2 i.prov#c.byc if ok_s3==1, vce(cluster prov)
    POSTZ `H' `y' C4 camp_i93
    di as txt "  done: `y'"
}
postclose `H'
use "$data/res_x24.dta", clear
assert _N==48
assert wp<.
export delimited using "$tab/res_x24.csv", replace
list, noobs abbreviate(10) sep(4)
foreach c in C1 C2 C3 C4 {
    count if col=="`c'" & wp<0.10
    di as txt "`c': wild p < 0.10 in " r(N) " of 12"
}

*===================================================================================================
*=== 6.5 Sample windows (Appendix Table A8) ===
* Produces Appendix Table A8 and the window results in the text of Section 6.5.
* Main specification on narrower birth-year windows that drop the earliest unexposed cohorts: born
* 1970-1992 (drops cohorts who entered primary school during the Cultural Revolution) and 1971-1992
* (7 unexposed, 8 partly exposed, 7 fully exposed cohorts). Ladder C1-C4, nine outcomes; outcomes are
* not re-standardised.
*   Writes  output/tables/res_x28.csv
*===================================================================================================
use "$data/analysis.dta", clear

tab birthy if ok_s3==1, su(camp)
tempname H
postfile `H' str16 y str6 win str4 col double(b se p wp wlo whi N) using "$data/res_x28.dta", replace
cap program drop POSTZ
program POSTZ
    args H y win col z
    local b = _b[`z']
    local se = _se[`z']
    assert `se'>0 & `se'<.
    local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
    boottest `z', reps($REPS) seed($BSEED) weight(rademacher) nograph
    local wp = r(p)
    matrix CI = r(CI)
    post `H' ("`y'") ("`win'") ("`col'") (`b') (`se') (`p') (`wp') (CI[1,1]) (CI[rowsof(CI),2]) (e(N))
end
foreach w in 1970 1971 {
    foreach y of global Y9 {
        qui regress `y' camp_i93 $CTL $FE1 if ok_s3==1 & birthy>=`w', vce(cluster prov)
        POSTZ `H' `y' w`w' C1 camp_i93
        qui regress `y' camp_i93 $CTL $FE2 if ok_s3==1 & birthy>=`w', vce(cluster prov)
        POSTZ `H' `y' w`w' C2 camp_i93
        qui regress `y' camp_i93 tr_i93 $CTL $FE2 if ok_s3==1 & birthy>=`w', vce(cluster prov)
        POSTZ `H' `y' w`w' C3 camp_i93
        qui regress `y' camp_i93 $CTL $FE2 i.prov#c.byc if ok_s3==1 & birthy>=`w', vce(cluster prov)
        POSTZ `H' `y' w`w' C4 camp_i93
        di as txt "  done: `w' `y'"
    }
}
postclose `H'
use "$data/res_x28.dta", clear
assert _N==72
assert wp<.
export delimited using "$tab/res_x28.csv", replace
list, noobs abbreviate(10) sep(4)

*===================================================================================================
*=== 6.5 Other definitions, controls and samples (Appendix Table A10) ===
* Produces Appendix Table A10 and the text of Section 6.5 (range across definitions, leave one province
* out, dropping the municipalities) and the sibling results quoted in Section 6.4.
* Main specification (C2; outcomes are not re-standardised):
*   res_x34_c1  other exposure definitions: only cohorts with camp = 0 or 1 (drop births
*               1978-1985); start year 1992 or 1994
*   res_x34_c3  scale thresholds: scale score required at least 4 (m4) or all 5 (m5) answered
*               statements
*   res_x34_c4  control sets: sex only; sex, ethnic minority and hukou at 12
*   res_x34_c5  leave one province out (no bootstrap); drop the three municipalities 11, 12, 31
*   res_x34_c6  number of siblings: sibling-count group x birth-year fixed effects; excluding only
*               children
*   Writes  output/tables/res_x34_c1.csv, res_x34_c3.csv, res_x34_c4.csv, res_x34_c5.csv,
*           res_x34_c6.csv
*===================================================================================================
use "$data/analysis.dta", clear
CHECKMAIN

local ITEMS c1 c3 c4 c5 c6
foreach it of local ITEMS {
    tempname H`it'
    postfile `H`it'' str16 y str16 grp str16 col double(b se p wp wlo whi N) using "$data/res_x34_`it'.dta", replace
}

*---------------- other exposure definitions (res_x34_c1) ----------------
* (a) only cohorts with camp = 0 or 1 (drop births 1978-1985)
assert inlist(camp, 0, 1) if ok_s3==1 & !inrange(birthy, 1978, 1985)
assert camp>0 & camp<1 if ok_s3==1 & inrange(birthy, 1978, 1985)
* (b) start year Y: camp_Y = min(max(birthy + 15 - (Y-1), 0), 9)/9
foreach Y in 1992 1993 1994 {
    gen double camp_`Y' = min(max(birthy + 15 - (`Y'-1), 0), 9)/9
    gen double camp`Y'_i93 = camp_`Y'*intensity1993
}
assert camp_1993==camp
tab birthy if ok_s3==1 & inrange(birthy, 1974, 1988), su(camp_1992)
tab birthy if ok_s3==1 & inrange(birthy, 1974, 1988), su(camp_1994)
foreach y of global Y9 {
    qui regress `y' camp_i93 $CTL $FE2 if ok_s3==1 & !inrange(birthy, 1978, 1985), vce(cluster prov)
    PZ, h(`Hc1') y(`y') g(a_camp01) c(C2) z(camp_i93)
    foreach Y in 1992 1994 {
        qui regress `y' camp`Y'_i93 $CTL $FE2 if ok_s3==1, vce(cluster prov)
        PZ, h(`Hc1') y(`y') g(b_start`Y') c(C2) z(camp`Y'_i93)
    }
    di as txt "  done: c1 `y'"
}

*---------------- scale thresholds (res_x34_c3) ----------------
foreach g in ext int {
    gen double `g'_m4_raw = `g'_mean if n_`g'>=4
    gen double `g'_m5_raw = `g'_mean if n_`g'==5
    egen double `g'_m4 = std(`g'_m4_raw) if s0==1
    egen double `g'_m5 = std(`g'_m5_raw) if s0==1
}
su ext_m3 ext_m4 ext_m5 int_m3 int_m4 int_m5 if ok_s3==1
foreach y in ext_m4 ext_m5 int_m4 int_m5 {
    qui regress `y' camp_i93 $CTL $FE2 if ok_s3==1, vce(cluster prov)
    PZ, h(`Hc3') y(`y') g(all) c(C2) z(camp_i93)
}

*---------------- control sets (res_x34_c4) ----------------
foreach y of global Y9 {
    qui regress `y' camp_i93 gender $FE2 if ok_s3==1, vce(cluster prov)
    PZ, h(`Hc4') y(`y') g(i_gender) c(C2) z(camp_i93)
    qui regress `y' camp_i93 gender minor farmage12 $FE2 if ok_s3==1, vce(cluster prov)
    PZ, h(`Hc4') y(`y') g(ii_minor_hukou) c(C2) z(camp_i93)
    di as txt "  done: c4 `y'"
}

*---------------- leave one province out (no bootstrap); drop 11, 12, 31 (bootstrap) (res_x34_c5) ----------------
qui levelsof prov if ok_s3==1, local(PROVS)
local np : word count `PROVS'
assert `np'==25
foreach y of global Y9 {
    foreach q of local PROVS {
        qui regress `y' camp_i93 $CTL $FE2 if ok_s3==1 & prov!=`q', vce(cluster prov)
        assert e(N_clust)==24
        PZ, h(`Hc5') y(`y') g(drop_`q') c(C2) z(camp_i93) noboot
    }
    qui regress `y' camp_i93 $CTL $FE2 if ok_s3==1 & !inlist(prov, 11, 12, 31), vce(cluster prov)
    assert e(N_clust)==22
    PZ, h(`Hc5') y(`y') g(drop_11_12_31) c(C2) z(camp_i93)
    di as txt "  done: c5 `y'"
}

*---------------- number of siblings (res_x34_c6) ----------------
gen byte sibg = min(hh_sibling, 4) if !missing(hh_sibling)
tab sibg if ok_s3==1
foreach y of global Y9 {
    qui regress `y' camp_i93 $CTL $FE2 i.sibg#i.birthy if ok_s3==1, vce(cluster prov)
    PZ, h(`Hc6') y(`y') g(i_sibg_x_birthy) c(C2) z(camp_i93)
    qui regress `y' camp_i93 $CTL $FE2 if ok_s3==1 & hh_sibling!=0, vce(cluster prov)
    PZ, h(`Hc6') y(`y') g(ii_no_only_child) c(C2) z(camp_i93)
    di as txt "  done: c6 `y'"
}

*---------------- close and export ----------------
foreach it of local ITEMS {
    postclose `H`it''
}
local nc1 = 27
local nc3 = 4
local nc4 = 18
local nc5 = 9*25 + 9
local nc6 = 18
foreach it of local ITEMS {
    use "$data/res_x34_`it'.dta", clear
    di as txt "res_x34_`it': " _N " rows (expected `n`it'')"
    assert _N==`n`it''
    if "`it'"=="c5" {
        assert wp<. if grp=="drop_11_12_31"
        assert wp==. if grp!="drop_11_12_31"
    }
    else assert wp<.
    export delimited using "$tab/res_x34_`it'.csv", replace
    list, noobs abbreviate(12) sep(0)
}

*===================================================================================================
*=== 6.6 Who is in the sample ===
* Produces Table 14.
* CFPS 2010 household rosters. Population: every roster member born 1964-1992, whether or not he or
* she completed the adult questionnaire (resp_adult = pid in the 2010 adult file). The roster does
* not record the province at age 12, so Intensity and the province fixed effects use the household's
* current province. Exposure: camp from the roster birth year, times intensity1993. Specification:
* i.gender i.birthy i.prov i.region#i.birthy, province clustering, wild cluster bootstrap.
*   res_x44_d   resp_adult, columns C1 (no region x birth-year FE), C2, C3 (+ Intensity x linear
*               birth-year trend), C4 (+ province-specific linear birth-year trends)
*   res_x34_c7  baseline only: resp_adult (all; birth month known), lives at home (athome),
*               resp_adult among those at home; and, as a check of the current-province proxy, the
*               first stage for completed junior high among respondents with current-province vs
*               age-12-province assignment
*   Reads   raw/cfps2010/cfps2010adult_202008.dta, raw/cfps2010/cfps2010famconf_202008.dta,
*           data/analysis.dta, data/intensity_1993.dta
*   Writes  output/tables/res_x44_d.csv, res_x34_c7.csv
*===================================================================================================
*---------------- baseline rows and the proxy check (res_x34_c7) ----------------
tempname Hc7
postfile `Hc7' str16 y str16 grp str16 col double(b se p wp wlo whi N) using "$data/res_x34_c7.dta", replace
use pid ok_s1 dedu9 prov using "$data/analysis.dta", clear
rename prov prov12
tempfile ana
save `ana'
use pid using "$raw/cfps2010/cfps2010adult_202008.dta", clear
isid pid
assert _N==33598
tempfile adult
save `adult'
use pid provcd tb2_a_p birthy_best tb1m_a_p tb6_a_p using "$raw/cfps2010/cfps2010famconf_202008.dta", clear
isid pid
assert _N==57152
merge 1:1 pid using `adult'
assert _merge!=2
gen byte resp_adult = _merge==3
drop _merge
keep if inrange(birthy_best, 1964, 1992)
assert _N==25402
rename birthy_best birthy
drop if tb2_a_p<0 | missing(tb2_a_p)
assert inlist(tb2_a_p, 0, 1)
gen byte gender = tb2_a_p
gen prov = provcd
qui levelsof prov, local(cprovs)
local ncprov : word count `cprovs'
assert `ncprov'==25
gen region = floor(prov/10)
gen byte mmiss = !inrange(tb1m_a_p, 1, 12)
merge m:1 prov using "$data/intensity_1993.dta", keep(master match)
assert _merge==3
drop _merge
gen double camp = min(max(birthy + 15 - 1992, 0), 9)/9
gen double camp_i93 = camp*intensity1993
gen byte athome = tb6_a_p==1
count
su resp_adult athome mmiss camp intensity1993 camp_i93
merge 1:1 pid using `ana'
drop if _merge==2
assert resp_adult==1 if _merge==3 & ok_s1==1
drop _merge
* proxy quality (descriptive)
count if ok_s1==1
local nok = r(N)
count if ok_s1==1 & prov==prov12
di as txt "share of ok_s1 respondents (in the roster population) with current province == age-12 province = " %6.4f r(N)/`nok' "  (" r(N) " / `nok')"
tempfile r0
save `r0'
use "$data/intensity_1993.dta", clear
rename prov prov12
rename intensity1993 i93_12
keep prov12 i93_12
tempfile i9312
save `i9312'
use `r0', clear
merge m:1 prov12 using `i9312', keep(master match)
assert _merge==3 if ok_s1==1
drop _merge
gen double camp_i93_12 = camp*i93_12
gen region12 = floor(prov12/10)
qui regress dedu9 camp_i93 i.gender i.birthy i.prov i.region#i.birthy if ok_s1==1 & resp_adult==1, vce(cluster prov)
PZ, h(`Hc7') y(dedu9) g(proxy_currprov) c(ok_s1_resp) z(camp_i93)
di as txt "proxy: dedu9 first stage, current-province assignment = " %7.4f _b[camp_i93]
qui regress dedu9 camp_i93_12 i.gender i.birthy i.prov12 i.region12#i.birthy if ok_s1==1 & resp_adult==1, vce(cluster prov12)
PZ, h(`Hc7') y(dedu9) g(proxy_prov12) c(ok_s1_resp) z(camp_i93_12)
di as txt "proxy: dedu9 first stage, age-12-province assignment = " %7.4f _b[camp_i93_12]
foreach r in "main|resp_adult|1" "main_month|resp_adult|mmiss==0" "athome|athome|1" "resp_athome|resp_adult|athome==1" {
    tokenize "`r'", parse("|")
    qui regress `3' camp_i93 i.gender i.birthy i.prov i.region#i.birthy if `5', vce(cluster prov)
    assert e(N_clust)==25
    PZ, h(`Hc7') y(`3') g(`1') c(roster) z(camp_i93)
    qui su `3' if e(sample)
    di as txt "  c7 `1': mean of `3' = " %6.4f r(mean)
}
postclose `Hc7'

*---------------- resp_adult across the specification ladder (res_x44_d) ----------------
tempname Hd
postfile `Hd' str16 y str16 grp str8 col double(b se p wp wlo whi N mean) using "$data/res_x44_d.dta", replace
use pid using "$raw/cfps2010/cfps2010adult_202008.dta", clear
isid pid
assert _N==33598
tempfile adult
save `adult'
use pid provcd tb2_a_p birthy_best tb1m_a_p tb6_a_p using "$raw/cfps2010/cfps2010famconf_202008.dta", clear
isid pid
assert _N==57152
merge 1:1 pid using `adult'
assert _merge!=2
gen byte resp_adult = _merge==3
drop _merge
keep if inrange(birthy_best, 1964, 1992)
assert _N==25402
rename birthy_best birthy
drop if tb2_a_p<0 | missing(tb2_a_p)
assert inlist(tb2_a_p, 0, 1)
gen byte gender = tb2_a_p
gen prov = provcd
qui levelsof prov, local(cprovs)
local ncprov : word count `cprovs'
assert `ncprov'==25
gen region = floor(prov/10)
merge m:1 prov using "$data/intensity_1993.dta", keep(master match) keepusing(intensity1993)
assert _merge==3
drop _merge
gen double camp = min(max(birthy + 15 - 1992, 0), 9)/9
gen double camp_i93 = camp*intensity1993
gen double byc = birthy - 1978
gen double tr_i93 = byc*intensity1993
su resp_adult camp intensity1993 camp_i93
qui regress resp_adult camp_i93 i.gender i.birthy i.prov, vce(cluster prov)
assert e(N_clust)==25
PZM, h(`Hd') y(resp_adult) g(roster) c(C1) z(camp_i93)
qui regress resp_adult camp_i93 i.gender i.birthy i.prov i.region#i.birthy, vce(cluster prov)
assert e(N_clust)==25
di as txt "check roster C2: " %12.9f _b[camp_i93] "  N " e(N)
assert abs(_b[camp_i93] - (-.8713028809160558)) < 1e-6
assert e(N)==25401
PZM, h(`Hd') y(resp_adult) g(roster) c(C2) z(camp_i93)
qui regress resp_adult camp_i93 tr_i93 i.gender i.birthy i.prov i.region#i.birthy, vce(cluster prov)
assert e(N_clust)==25
PZM, h(`Hd') y(resp_adult) g(roster) c(C3) z(camp_i93)
qui regress resp_adult camp_i93 i.gender i.birthy i.prov i.region#i.birthy i.prov#c.byc, vce(cluster prov)
assert e(N_clust)==25
PZM, h(`Hd') y(resp_adult) g(roster) c(C4) z(camp_i93)
postclose `Hd'

*---------------- export ----------------
use "$data/res_x34_c7.dta", clear
assert _N==6
assert wp<.
export delimited using "$tab/res_x34_c7.csv", replace
list, noobs abbreviate(12) sep(0)
use "$data/res_x44_d.dta", clear
assert _N==4
assert wp<. & b<.
export delimited using "$tab/res_x44_d.csv", replace
list, noobs abbreviate(12) sep(0)

log close
