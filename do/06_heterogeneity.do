* 06_heterogeneity.do - heterogeneity (Section 7) and the appendix on the situation in 2010.
*   Section 7   first stage by hukou at 12 and sex; main specification by hukou at 12; women and men
*               in the farm-hukou sample
*   Appendix    situation in 2010 in the farm-hukou sample, and two checks on it
*   Reads   data/analysis.dta
*   Writes  output/tables/res_x27.csv, res_x31.csv, res_x34_b2.csv, res_x34_d5.csv, res_x43.csv
*   Log     log/06_heterogeneity.log
* Paper: Tables 15 and 16; Appendix Table A12 and its note; text of Sections 4 and 7.
* Each block starts from the analysis file and is self-contained.
* Run time: about 10 minutes (full run).
include "do/00_setup.do"
cap log close
log using "$logd/06_heterogeneity.log", replace text

*===================================================================================================
*=== 7 Heterogeneity: hukou at age 12 ===
* Produces Table 15 and the text of Sections 4 and 7 (completion before the policy by hukou; share of
* compliers with farm hukou).
*   res_x27  first stage (completed junior high on exposure x Intensity), baseline specification
*            (C2), for all respondents and by farm / non-farm hukou at 12 and sex; ymean = completion
*            among cohorts born 1964-1977 in the estimation sample
*   res_x31  main specification separately for farm and non-farm hukou at 12 (controls without
*            hukou): columns C2, C3, C4 and the placebo start year 1984 (cohorts with camp = 0);
*            nine outcomes, not re-standardised
*   Writes  output/tables/res_x27.csv, res_x31.csv
*===================================================================================================
use "$data/analysis.dta", clear

*---------------- first stage by hukou at 12 and sex (res_x27) ----------------
assert inlist(farmage12, 0, 1) & inlist(male, 0, 1) if ok_s3==1
tempname H
postfile `H' str12 grp double(b se p wp wlo whi N ymean) using "$data/res_x27.dta", replace
foreach g in "all|1" "farm|farmage12==1" "nonfarm|farmage12==0" "farm_f|farmage12==1 & male==0" "farm_m|farmage12==1 & male==1" "nonfarm_f|farmage12==0 & male==0" "nonfarm_m|farmage12==0 & male==1" {
    gettoken name cond : g, parse("|")
    local cond = substr("`cond'", 2, .)
    qui regress dedu9 camp_i93 $CTL $FE2 if ok_s3==1 & (`cond'), vce(cluster prov)
    local b = _b[camp_i93]
    local se = _se[camp_i93]
    local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
    local N = e(N)
    BT camp_i93
    local wp = r(p)
    local wlo = r(lo)
    local whi = r(hi)
    qui su dedu9 if e(sample) & birthy<=1977
    post `H' ("`name'") (`b') (`se') (`p') (`wp') (`wlo') (`whi') (`N') (r(mean))
}
postclose `H'
use "$data/res_x27.dta", clear
assert _N==7
export delimited using "$tab/res_x27.csv", replace
list, noobs abbreviate(10)

*---------------- main specification by hukou at 12 (res_x31) ----------------
use "$data/analysis.dta", clear
gen double camp_p = min(max(birthy + 15 - 1983, 0), 9)/9
gen double campp_i93 = camp_p*intensity1993
* controls without hukou at 12
global CTL_HK gender minor i.fedu_c i.medu_c hh_sibling hh_faway hh_maway hh_firstborn hh_fcpc hh_mcpc
tab farmage12 if ok_s3==1
tempname G
postfile `G' str16 y str8 grp str8 col double(b se p wp wlo whi N) using "$data/res_x31.dta", replace
cap program drop POSTZ
program POSTZ
    args H y grp col z
    local b = _b[`z']
    local se = _se[`z']
    assert `se'>0 & `se'<.
    local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
    boottest `z', reps($REPS) seed($BSEED) weight(rademacher) nograph
    local wp = r(p)
    matrix CI = r(CI)
    post `H' ("`y'") ("`grp'") ("`col'") (`b') (`se') (`p') (`wp') (CI[1,1]) (CI[rowsof(CI),2]) (e(N))
end
foreach g in 1 0 {
    local gn = cond(`g'==1, "farm", "nonfarm")
    foreach y of global Y9 {
        qui regress `y' camp_i93 $CTL_HK $FE2 if ok_s3==1 & farmage12==`g', vce(cluster prov)
        POSTZ `G' `y' `gn' C2 camp_i93
        qui regress `y' camp_i93 tr_i93 $CTL_HK $FE2 if ok_s3==1 & farmage12==`g', vce(cluster prov)
        POSTZ `G' `y' `gn' C3 camp_i93
        qui regress `y' camp_i93 $CTL_HK $FE2 i.prov#c.byc if ok_s3==1 & farmage12==`g', vce(cluster prov)
        POSTZ `G' `y' `gn' C4 camp_i93
        qui regress `y' campp_i93 $CTL_HK $FE2 if ok_s3==1 & farmage12==`g' & camp==0, vce(cluster prov)
        POSTZ `G' `y' `gn' placebo campp_i93
        di as txt "  done: `gn' `y'"
    }
}
postclose `G'
use "$data/res_x31.dta", clear
assert _N==72
assert wp<.
export delimited using "$tab/res_x31.csv", replace
list, noobs abbreviate(10) sep(4)

*===================================================================================================
*=== 7 Heterogeneity: women and men in the farm-hukou sample; Appendix: situation in 2010 ===
* Produces Table 16 (res_x34_b2) and Appendix Table A12 (res_x34_d5).
* Farm hukou at age 12; controls without hukou and sex. Women, men, and men minus women from a model
* in which every control, fixed effect and trend is interacted with sex.
*   res_x34_b2  nine outcomes, columns C3 (+ Intensity x linear birth-year trend) and C4
*               (+ province-specific linear birth-year trends)
*   res_x34_d5  situation in 2010, baseline (C2): lives outside the province of age 12, lives away
*               from the registered county, non-farm hukou now, lives in an urban area, employed, log
*               personal income
*   Writes  output/tables/res_x34_b2.csv, res_x34_d5.csv
*===================================================================================================
use "$data/analysis.dta", clear

assert inlist(male, 0, 1) if ok_s3==1
gen double camp_i93_m = camp_i93*male
gen double tr_i93_m   = tr_i93*male
global CTLF minor i.fedu_c i.medu_c hh_sibling hh_faway hh_maway hh_firstborn hh_fcpc hh_mcpc
global MALLF i.male#c.(minor hh_sibling hh_faway hh_maway hh_firstborn hh_fcpc hh_mcpc) ///
    i.male#i.fedu_c i.male#i.medu_c i.male#i.birthy i.male#i.birthq i.male#i.prov i.male#i.region#i.birthy

* checks: sample size and the first stage for women and men in the farm sample
qui count if ok_s3==1 & farmage12==1
assert r(N)==13706
qui regress dedu9 camp_i93 $CTLF $FE2 if ok_s3==1 & farmage12==1 & male==0, vce(cluster prov)
di as txt "check farm women dedu9: " %9.6f _b[camp_i93]
assert abs(_b[camp_i93] - 1.036513) < 5e-4
qui regress dedu9 camp_i93 $CTLF $FE2 if ok_s3==1 & farmage12==1 & male==1, vce(cluster prov)
di as txt "check farm men dedu9: " %9.6f _b[camp_i93]
assert abs(_b[camp_i93] - 0.361417) < 5e-4

foreach it in b2 d5 {
    tempname H`it'
    postfile `H`it'' str16 y str16 grp str16 col double(b se p wp wlo whi N) using "$data/res_x34_`it'.dta", replace
}

*---------------- nine outcomes, C3 and C4 (res_x34_b2) ----------------
foreach y of global Y9 {
    foreach col in C3 C4 {
        if "`col'"=="C3" {
            local ex  tr_i93
            local exd tr_i93 tr_i93_m
        }
        else {
            local ex  i.prov#c.byc
            local exd i.prov#c.byc i.male#i.prov#c.byc
        }
        qui regress `y' camp_i93 $CTLF $FE2 `ex' if ok_s3==1 & farmage12==1 & male==0, vce(cluster prov)
        local bf = _b[camp_i93]
        PZ, h(`Hb2') y(`y') g(farm_f) c(`col') z(camp_i93)
        qui regress `y' camp_i93 $CTLF $FE2 `ex' if ok_s3==1 & farmage12==1 & male==1, vce(cluster prov)
        local bm = _b[camp_i93]
        PZ, h(`Hb2') y(`y') g(farm_m) c(`col') z(camp_i93)
        qui regress `y' camp_i93 camp_i93_m i.male $CTLF $FE2 $MALLF `exd' if ok_s3==1 & farmage12==1, vce(cluster prov)
        di as txt "  b2 `y' `col': diff " %9.6f _b[camp_i93_m] "  separate " %9.6f (`bm'-`bf')
        assert abs(_b[camp_i93_m] - (`bm'-`bf')) < 1e-6
        PZ, h(`Hb2') y(`y') g(farm_diff) c(`col') z(camp_i93_m)
    }
    di as txt "  done: b2 `y'"
}

*---------------- situation in 2010 (farm sample; women, men, men minus women) (res_x34_d5) ----------------
foreach v in farmcurrent_10 urban10 migrant10 jobstatus_10 {
    tab `v' if ok_s3==1 & farmage12==1, missing
    tab `v' if ok_s3==1 & farmage12==1, missing nolabel
    cap noi label list `: value label `v''
}
su income_10 if ok_s3==1 & farmage12==1, detail
count if ok_s3==1 & farmage12==1 & income_10<0
count if ok_s3==1 & farmage12==1 & income_10==0
* farmcurrent_10 was recoded in 01_data.do (CFPS 2010 block): raw qa2 1 (farm) -> 1, 3 (non-farm) -> 0,
* others missing
gen byte nonfarm_now = 1 - farmcurrent_10 if inlist(farmcurrent_10, 0, 1)
gen byte urban_now = urban10 if inlist(urban10, 0, 1)
gen byte migrant_now = migrant10 if inlist(migrant10, 0, 1)
* current province = province of residence (provcd) in 2010; province at age 12 = prov
assert !missing(provinceidcurrent_res_10) if ok_s3==1
gen byte prov_moved = provinceidcurrent_res_10!=prov if ok_s3==1
* jobstatus_10 value label: 1 employed; 0/2 unemployed; 3 out of the labour force; 8, 9 not
* economically active / cannot tell; negative codes missing
gen byte employed = jobstatus_10==1 if inlist(jobstatus_10, 0, 1, 2, 3, 8, 9)
gen double lninc = ln(income_10) if income_10>0 & !missing(income_10)
tab nonfarm_now farmcurrent_10 if ok_s3==1 & farmage12==1, missing
tab employed jobstatus_10 if ok_s3==1 & farmage12==1, missing
su nonfarm_now urban_now migrant_now prov_moved employed lninc if ok_s3==1 & farmage12==1
foreach y in nonfarm_now urban_now migrant_now prov_moved employed lninc {
    qui regress `y' camp_i93 $CTLF $FE2 if ok_s3==1 & farmage12==1 & male==0, vce(cluster prov)
    local bf = _b[camp_i93]
    PZ, h(`Hd5') y(`y') g(farm_f) c(C2) z(camp_i93)
    qui regress `y' camp_i93 $CTLF $FE2 if ok_s3==1 & farmage12==1 & male==1, vce(cluster prov)
    local bm = _b[camp_i93]
    PZ, h(`Hd5') y(`y') g(farm_m) c(C2) z(camp_i93)
    qui regress `y' camp_i93 camp_i93_m i.male $CTLF $FE2 $MALLF if ok_s3==1 & farmage12==1, vce(cluster prov)
    di as txt "  d5 `y': diff " %9.6f _b[camp_i93_m] "  separate " %9.6f (`bm'-`bf')
    assert abs(_b[camp_i93_m] - (`bm'-`bf')) < 1e-6
    PZ, h(`Hd5') y(`y') g(farm_diff) c(C2) z(camp_i93_m)
}

*---------------- export ----------------
foreach it in b2 d5 {
    postclose `H`it''
}
local nb2 = 54
local nd5 = 18
foreach it in b2 d5 {
    use "$data/res_x34_`it'.dta", clear
    di as txt "res_x34_`it': " _N " rows (expected `n`it'')"
    assert _N==`n`it''
    assert wp<.
    export delimited using "$tab/res_x34_`it'.csv", replace
    list, noobs abbreviate(12) sep(0)
}

*===================================================================================================
*=== Appendix: situation in 2010, checks (note to Appendix Table A12) ===
* Produces the two checks in the note to Appendix Table A12.
* Situation in 2010 in the farm-hukou sample (outcomes as in res_x34_d5, previous block): the same
* regressions excluding respondents still in school in 2010, in the baseline (C2) and with
* province-specific linear birth-year trends (C4); women, men, and men minus women from a model in
* which every control, fixed effect and trend is interacted with sex. Also "still in school in 2010"
* (insch) as an outcome in the full farm sample.
*   Writes  output/tables/res_x43.csv
*===================================================================================================
use "$data/analysis.dta", clear

assert inlist(male, 0, 1) if ok_s3==1
gen double camp_i93_m = camp_i93*male
global CTLF minor i.fedu_c i.medu_c hh_sibling hh_faway hh_maway hh_firstborn hh_fcpc hh_mcpc
global MALLF i.male#c.(minor hh_sibling hh_faway hh_maway hh_firstborn hh_fcpc hh_mcpc) ///
    i.male#i.fedu_c i.male#i.medu_c i.male#i.birthy i.male#i.birthq i.male#i.prov i.male#i.region#i.birthy
gen byte nonfarm_now = 1 - farmcurrent_10 if inlist(farmcurrent_10, 0, 1)
gen byte urban_now = urban10 if inlist(urban10, 0, 1)
gen byte migrant_now = migrant10 if inlist(migrant10, 0, 1)
gen byte prov_moved = provinceidcurrent_res_10!=prov if ok_s3==1
gen byte employed = jobstatus_10==1 if inlist(jobstatus_10, 0, 1, 2, 3, 8, 9)
gen double lninc = ln(income_10) if income_10>0 & !missing(income_10)
tab atschool2010 if ok_s3==1 & farmage12==1, missing
tab atschool2010 if ok_s3==1 & farmage12==1, missing nolabel
gen byte insch = atschool2010==1 if !missing(atschool2010) & atschool2010>=0
tab birthy insch if ok_s3==1 & farmage12==1, row nofreq missing
gen byte keep = ok_s3==1 & farmage12==1 & insch!=1
* check against res_x34_d5.csv: full farm sample, women, prov_moved
qui regress prov_moved camp_i93 $CTLF $FE2 if ok_s3==1 & farmage12==1 & male==0, vce(cluster prov)
assert abs(_b[camp_i93] - 0.319) < 2e-3

tempname H
postfile `H' str12 y str10 grp str4 col double(b se p wp wlo whi N) using "$data/res_x43.dta", replace
cap program drop PZ2
program PZ2
    args H y g c z
    local b = _b[`z']
    local se = _se[`z']
    assert `se'>0 & `se'<.
    local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
    boottest `z', reps($REPS) seed($BSEED) weight(rademacher) nograph
    matrix CI = r(CI)
    post `H' ("`y'") ("`g'") ("`c'") (`b') (`se') (`p') (r(p)) (CI[1,1]) (CI[rowsof(CI),2]) (e(N))
end
* still in school as an outcome (full farm sample)
foreach sx in 0 1 {
    local g = cond(`sx'==0, "farm_f", "farm_m")
    qui regress insch camp_i93 $CTLF $FE2 if ok_s3==1 & farmage12==1 & male==`sx', vce(cluster prov)
    PZ2 `H' insch `g' C2 camp_i93
    qui regress insch camp_i93 $CTLF $FE2 i.prov#c.byc if ok_s3==1 & farmage12==1 & male==`sx', vce(cluster prov)
    PZ2 `H' insch `g' C4 camp_i93
}
foreach y in nonfarm_now urban_now migrant_now prov_moved employed lninc {
    foreach c in C2 C4 {
        local tr = cond("`c'"=="C4", "i.prov#c.byc", "")
        local trm = cond("`c'"=="C4", "i.male#i.prov#c.byc", "")
        qui regress `y' camp_i93 $CTLF $FE2 `tr' if keep==1 & male==0, vce(cluster prov)
        local bf = _b[camp_i93]
        PZ2 `H' `y' farm_f `c' camp_i93
        qui regress `y' camp_i93 $CTLF $FE2 `tr' if keep==1 & male==1, vce(cluster prov)
        local bm = _b[camp_i93]
        PZ2 `H' `y' farm_m `c' camp_i93
        qui regress `y' camp_i93 camp_i93_m i.male $CTLF $FE2 $MALLF `tr' `trm' if keep==1, vce(cluster prov)
        assert abs(_b[camp_i93_m] - (`bm'-`bf')) < 1e-6
        PZ2 `H' `y' farm_diff `c' camp_i93_m
    }
    di as txt "  done: `y'"
}
postclose `H'
use "$data/res_x43.dta", clear
assert _N==4+6*2*3
export delimited using "$tab/res_x43.csv", replace
list, noobs sep(6)

log close
