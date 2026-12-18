* 03_main_results.do - the main estimates: the two start dates of Section 1.1 and the main results of
* Section 4 (first stage, reduced form across the specification ladder, OLS and 2SLS).
*   Reads   data/analysis.dta
*   Writes  output/tables/res_x38.csv     two start dates x two Intensity measures
*           output/tables/res_x21.csv     first stage and reduced form, specification ladder C1-C4,
*                                         placebo start year 1984, both Intensity measures
*           output/tables/res_x23_iv.csv, res_x26_ols.csv, res_x45.csv   2SLS and OLS
*   Log     log/03_main_results.log
* Paper: Tables 1, 3, 4, 11 and the first rows of Table 6; Appendix Table A9; the baseline columns
* of Tables 12, A8, A10, A11 and A7; most numbers in the text.
* Specification (controls $CTL, fixed effects $FE1/$FE2, ladder C1-C4) and the helper programs are
* defined in 00_setup.do. Each block starts from the analysis file and is self-contained.
* Run time: about 15 minutes (full run).
include "do/00_setup.do"
cap log close
log using "$logd/03_main_results.log", replace text

*===================================================================================================
*=== 1.1 Institutional background: two start dates ===
* Produces Table 1 (completed junior high) and Appendix Table A9 (all outcomes); text of Section 1.
* Law exposure (treatment: share of the nine years of compulsory schooling after the 1986 law took
* effect in the province) and exposure to the 1993 drive (camp), each multiplied by the same
* Intensity: intensity (born 1961-65, 1990 census) or intensity1993 (born 1973-77, 2000 census).
* Models: law alone, 1993 alone, both (with the joint test that both coefficients are zero; the joint
* rows store the F statistic in column b). Baseline controls and fixed effects.
*   Writes  output/tables/res_x38.csv
*===================================================================================================
use "$data/analysis.dta", clear

assert !missing(treatment, intensity, intensity1993, kpos) if ok_s3==1
assert abs(did - treatment*intensity) < 1e-6 if ok_s3==1
gen double law_i90  = treatment*intensity
gen double law_i93  = treatment*intensity1993
gen double camp_i90 = camp*intensity
corr law_i90 camp_i90 law_i93 camp_i93 if ok_s3==1

tempname H
postfile `H' str16 y str4 iver str6 model str10 term double(b se p wp wlo whi N) using "$data/res_x38.dta", replace
cap program drop POSTC
program POSTC
    args H y int model term z
    local b = _b[`z']
    local se = _se[`z']
    assert `se'>0 & `se'<.
    local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
    boottest `z', reps($REPS) seed($BSEED) weight(rademacher) nograph
    matrix CI = r(CI)
    post `H' ("`y'") ("`int'") ("`model'") ("`term'") (`b') (`se') (`p') (r(p)) (CI[1,1]) (CI[rowsof(CI),2]) (e(N))
end
foreach y of global Y9 {
    foreach I in i90 i93 {
        qui regress `y' treatment law_`I' $X_S3 if ok_s3==1, vce(cluster prov)
        POSTC `H' `y' `I' law law law_`I'
        if "`y'"=="dedu9" & "`I'"=="i90" assert abs(_b[law_i90] - 0.667) < 1e-3
        qui regress `y' camp_`I' $X_S3 if ok_s3==1, vce(cluster prov)
        POSTC `H' `y' `I' camp camp camp_`I'
        if "`y'"=="dedu9" & "`I'"=="i93" assert abs(_b[camp_i93] - 0.8389) < 5e-4
        if "`y'"=="ext_m3" & "`I'"=="i93" assert abs(_b[camp_i93] - (-1.0149)) < 5e-4
        qui regress `y' treatment law_`I' camp_`I' $X_S3 if ok_s3==1, vce(cluster prov)
        if "`y'"=="dedu9" & "`I'"=="i90" assert abs(_b[law_i90] - 0.208) < 1e-3 & abs(_b[camp_i90] - 0.568) < 1e-3
        POSTC `H' `y' `I' both law law_`I'
        POSTC `H' `y' `I' both camp camp_`I'
        qui test law_`I' camp_`I'
        local F = r(F)
        local pc = r(p)
        local N = e(N)
        boottest (law_`I') (camp_`I'), reps($REPS) seed($BSEED) weight(rademacher) nograph
        post `H' ("`y'") ("`I'") ("both") ("joint") (`F') (.) (`pc') (r(p)) (.) (.) (`N')
    }
    di as txt "  done: `y'  $S_TIME"
}
postclose `H'

use "$data/res_x38.dta", clear
assert _N==9*2*5
assert wp<.
export delimited using "$tab/res_x38.csv", replace
list, noobs sep(5)

*===================================================================================================
*=== 4 Main results: first stage and reduced form ===
* Produces Tables 3 (first stage), 4 (reduced form), 11 (cohort trends, Section 6.2), the first rows of
* Table 6, and the baseline columns of Tables 12, A8, A10, A11 and A7.
* Reduced form and first stage of the main specification, specification ladder C1-C4, and a placebo
* start year (1984) among unexposed cohorts.
*   Writes  output/tables/res_x21.csv
*   Rows    nine outcomes ($Y9) x two Intensity measures (ver: i93 = intensity1993, the main
*           specification; i90 = intensity, born 1961-65, 1990 census) x columns:
*             C1 no region x birth-year FE   C2 baseline   C3 + Intensity x linear birth-year trend
*             C4 + province-specific linear birth-year trends
*             placebo  exposure computed as if the drive had started in 1984 x Intensity, cohorts
*                      born 1964-1977 only (camp = 0)
*===================================================================================================
use "$data/analysis.dta", clear

gen double camp_p = min(max(birthy + 15 - 1983, 0), 9)/9
gen double i90 = intensity
gen double i93 = intensity1993
gen double camp_i90  = camp*i90
gen double tr_i90    = byc*i90
gen double campp_i90 = camp_p*i90
gen double campp_i93 = camp_p*i93
assert camp_i93 == camp*i93 if ok_s3==1
tab birthy if ok_s3==1 & camp==0, su(camp_p)

tempname H
postfile `H' str16 y str4 ver str8 col double(b se p wp wlo whi N) using "$data/res_x21.dta", replace
cap program drop POSTZ
program POSTZ
    args H y ver col z
    local b = _b[`z']
    local se = _se[`z']
    assert `se'>0 & `se'<.
    local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
    boottest `z', reps($REPS) seed($BSEED) weight(rademacher) nograph
    local wp = r(p)
    matrix CI = r(CI)
    post `H' ("`y'") ("`ver'") ("`col'") (`b') (`se') (`p') (`wp') (CI[1,1]) (CI[rowsof(CI),2]) (e(N))
end
foreach y of global Y9 {
    foreach v in 90 93 {
        qui regress `y' camp_i`v' $CTL $FE1 if ok_s3==1, vce(cluster prov)
        POSTZ `H' `y' i`v' C1 camp_i`v'
        qui regress `y' camp_i`v' $CTL $FE2 if ok_s3==1, vce(cluster prov)
        POSTZ `H' `y' i`v' C2 camp_i`v'
        qui regress `y' camp_i`v' tr_i`v' $CTL $FE2 if ok_s3==1, vce(cluster prov)
        POSTZ `H' `y' i`v' C3 camp_i`v'
        qui regress `y' camp_i`v' $CTL $FE2 i.prov#c.byc if ok_s3==1, vce(cluster prov)
        POSTZ `H' `y' i`v' C4 camp_i`v'
        qui regress `y' campp_i`v' $CTL $FE2 if ok_s3==1 & camp==0, vce(cluster prov)
        POSTZ `H' `y' i`v' placebo campp_i`v'
    }
    di as txt "  done: `y'"
}
postclose `H'
use "$data/res_x21.dta", clear
assert _N==90
assert wp<.
* the baseline coefficients behind the text (C2, intensity1993)
assert abs(b - (-1.0149)) < 5e-4 if y=="ext_m3"  & ver=="i93" & col=="C2"
assert abs(b - 0.8389)    < 5e-4 if y=="dedu9"   & ver=="i93" & col=="C2"
assert abs(b - (-2.4668)) < 5e-4 if y=="n_dk"    & ver=="i93" & col=="C2"
assert N==16248 if y=="dedu9" & col!="placebo"
export delimited using "$tab/res_x21.csv", replace
list, noobs abbreviate(10) sep(5)

*===================================================================================================
*=== 4 Main results: OLS and 2SLS ===
* Produces the OLS, 2SLS, Anderson-Rubin p and first-stage F columns of Table 4; text of Section 4.
* Outcome on completed junior high (dedu9), OLS and instrumented by exposure x Intensity (camp_i93).
* Baseline controls and fixed effects (C2); province clustering; wild cluster bootstrap (WRE for
* 2SLS) and Anderson-Rubin test.
*   Writes  output/tables/res_x23_iv.csv    2SLS: vocabulary, mathematics, external, internal scale
*           output/tables/res_x26_ols.csv   OLS: the same four outcomes
*           output/tables/res_x45.csv       OLS and 2SLS: number of "don't know" answers
*===================================================================================================
use "$data/analysis.dta", clear
CHECKMAIN

*---------------- 2SLS: test scores and the two scales ----------------
tempname G
postfile `G' str16 y double(rf rf_wp b se wp wlo whi arp arlo arhi fsF N) using "$data/res_x23_iv.dta", replace
foreach y in wordtest mathtest ext_m3 int_m3 {
    qui regress `y' camp_i93 $CTL $FE2 if ok_s3==1, vce(cluster prov)
    local rf = _b[camp_i93]
    BT camp_i93
    local rfwp = r(p)
    qui regress dedu9 camp_i93 $CTL $FE2 if ok_s3==1 & !missing(`y'), vce(cluster prov)
    local fsF = (_b[camp_i93]/_se[camp_i93])^2
    qui ivregress 2sls `y' $CTL $FE2 (dedu9 = camp_i93) if ok_s3==1, vce(cluster prov) small
    local b = _b[dedu9]
    local se = _se[dedu9]
    local N = e(N)
    BT dedu9
    local wp = r(p)
    local wlo = r(lo)
    local whi = r(hi)
    BT dedu9, ar
    post `G' ("`y'") (`rf') (`rfwp') (`b') (`se') (`wp') (`wlo') (`whi') (r(p)) (r(lo)) (r(hi)) (`fsF') (`N')
    di as txt "  done: 2SLS `y'"
}
postclose `G'
use "$data/res_x23_iv.dta", clear
assert _N==4
assert wp<. & arp<.
export delimited using "$tab/res_x23_iv.csv", replace
list, noobs abbreviate(10)

*---------------- OLS: test scores and the two scales ----------------
use "$data/analysis.dta", clear
tempname H
postfile `H' str16 y double(b se p wp wlo whi N) using "$data/res_x26_ols.dta", replace
foreach y in wordtest mathtest ext_m3 int_m3 {
    qui regress `y' dedu9 $CTL $FE2 if ok_s3==1, vce(cluster prov)
    local b = _b[dedu9]
    local se = _se[dedu9]
    local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
    local N = e(N)
    BT dedu9
    post `H' ("`y'") (`b') (`se') (`p') (r(p)) (r(lo)) (r(hi)) (`N')
}
postclose `H'
use "$data/res_x26_ols.dta", clear
assert _N==4
assert wp<.
export delimited using "$tab/res_x26_ols.csv", replace
list, noobs abbreviate(10)

*---------------- OLS and 2SLS: number of "don't know" answers ----------------
use "$data/analysis.dta", clear
assert !missing(n_dk) if ok_s3==1
tempname K
postfile `K' str16 y str8 est double(b se p wp wlo whi arp arlo arhi fsF rf N) using "$data/res_x45.dta", replace
* OLS
qui regress n_dk dedu9 $CTL $FE2 if ok_s3==1, vce(cluster prov)
local b = _b[dedu9]
local se = _se[dedu9]
local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
local N = e(N)
BT dedu9
post `K' ("n_dk") ("ols") (`b') (`se') (`p') (r(p)) (r(lo)) (r(hi)) (.) (.) (.) (.) (.) (`N')
* 2SLS
qui regress n_dk camp_i93 $CTL $FE2 if ok_s3==1, vce(cluster prov)
local rf = _b[camp_i93]
qui regress dedu9 camp_i93 $CTL $FE2 if ok_s3==1 & !missing(n_dk), vce(cluster prov)
local fsF = (_b[camp_i93]/_se[camp_i93])^2
qui ivregress 2sls n_dk $CTL $FE2 (dedu9 = camp_i93) if ok_s3==1, vce(cluster prov) small
local b = _b[dedu9]
local se = _se[dedu9]
local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
local N = e(N)
BT dedu9
local wp = r(p)
local wlo = r(lo)
local whi = r(hi)
BT dedu9, ar
post `K' ("n_dk") ("iv") (`b') (`se') (`p') (`wp') (`wlo') (`whi') (r(p)) (r(lo)) (r(hi)) (`fsF') (`rf') (`N')
postclose `K'
use "$data/res_x45.dta", clear
assert _N==2
assert wp<.
export delimited using "$tab/res_x45.csv", replace
list, noobs abbreviate(10)

log close
