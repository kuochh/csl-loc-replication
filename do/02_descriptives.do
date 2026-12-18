* 02_descriptives.do - descriptive statistics of Section 2 (Data and measurement), Section 3 (Intensity
* by province) and Appendix A. No regressions.
*   Reads   data/analysis.dta
*   Writes  output/tables/intensity1993_by_province.csv   Intensity by province: Figure 1 (right
*                                                          panel), Table 3 (mean Intensity); mean, SD
*                                                          and range in Section 3
*           output/tables/desc_x13_summary.csv            means and SDs, all / men / women: Table 2,
*                                                          Appendix Table A2
*           output/tables/desc_x34_bycohort.csv           means by exposure group: Table 2, Appendix
*                                                          Table A3
*           output/tables/res_x44_a.csv                   Cronbach's alpha of the two scales and of
*                                                          the ten statements; correlation of the two
*                                                          scale scores (text of Section 2)
*   Log     log/02_descriptives.log
* The other descriptive tables of the paper (Tables 5 and 7) are computed by python/descriptives.py.
* Estimation sample ok_s3 (16,248). Both scales in the agreement direction.
* Run time: under 1 minute.
include "do/00_setup.do"
cap log close
log using "$logd/02_descriptives.log", replace text

*===================================================================================================
*=== 2 Data and measurement; Appendix A: descriptive statistics ===
* Produces Table 2, Appendix Tables A2 and A3, the Intensity values of Figure 1 and Table 3, and the
* reliability figures of Section 2 (outputs listed above).
*===================================================================================================
use "$data/analysis.dta", clear

*---------------- Intensity by province (25 provinces of the sample) ----------------
preserve
keep if ok_s3==1
collapse (first) intensity intensity2000 intensity1993 n1993 (count) n_cfps=intensity, by(prov)
assert _N==25
su intensity intensity1993 intensity2000 n1993
corr intensity intensity2000 intensity1993
decode prov, gen(prov_name)
export delimited prov prov_name intensity intensity2000 intensity1993 n1993 using "$tab/intensity1993_by_province.csv", replace
restore

*---------------- summary statistics: all, men, women ----------------
forvalues j = 1/5 {
    gen byte fedu_`j' = fedu_c==`j'
    gen byte medu_`j' = medu_c==`j'
}
gen byte fedu_9 = fedu_c==9
gen byte medu_9 = medu_c==9
local DV ext_m3 int_m3 ext_m3_raw int_m3_raw has_ext_m3 has_int_m3 n_dk dedu9 eduy ///
    wordtest mathtest wordtest_raw mathtest_raw ///
    male minor farmage12 fedu_1 fedu_2 fedu_3 fedu_4 fedu_5 fedu_9 medu_1 medu_2 medu_3 medu_4 medu_5 medu_9 ///
    hh_sibling hh_faway hh_maway hh_firstborn hh_fcpc hh_mcpc treatment intensity birthy
postfile DS str8 group str16 var double(mean sd N) using "$data/desc_x13_summary.dta", replace
foreach g in all male female {
    local gc 1
    if "`g'"=="male"   local gc male==1
    if "`g'"=="female" local gc male==0
    foreach v of local DV {
        qui su `v' if ok_s3==1 & (`gc')
        post DS ("`g'") ("`v'") (r(mean)) (r(sd)) (r(N))
    }
}
postclose DS
qui count if ok_s3==1 & (wordtest_raw<0 | mathtest_raw<0)
di as txt "estimation sample with negative raw test scores: " r(N)
preserve
use "$data/desc_x13_summary.dta", clear
assert N>=30
export delimited using "$tab/desc_x13_summary.csv", replace
list, noobs sep(0) abbreviate(10)
restore

*---------------- means by exposure group ----------------
tempname DS2
postfile `DS2' str20 group str16 var double(mean sd N) using "$data/desc_x34_bycohort.dta", replace
foreach g in "unexposed_1964_1977|inrange(birthy,1964,1977)" "partial_1978_1985|inrange(birthy,1978,1985)" "full_1986_1992|inrange(birthy,1986,1992)" {
    gettoken name cond : g, parse("|")
    local cond = substr("`cond'", 2, .)
    foreach v of local DV {
        qui su `v' if ok_s3==1 & (`cond')
        post `DS2' ("`name'") ("`v'") (r(mean)) (r(sd)) (r(N))
    }
}
postclose `DS2'
* the three groups partition the sample, and camp is 0 / in (0,1) / 1 in them
qui count if ok_s3==1 & inrange(birthy, 1964, 1992)
assert r(N)==16248
assert camp==0 if ok_s3==1 & birthy<=1977
assert camp==1 if ok_s3==1 & birthy>=1986
preserve
use "$data/desc_x34_bycohort.dta", clear
assert _N==3*37
export delimited using "$tab/desc_x34_bycohort.csv", replace
list, noobs abbreviate(12) sep(37)
restore

*---------------- reliability ----------------
* Cronbach's alpha (items as coded, option asis; complete answers to the statements of the scale)
global ext loc_fsocs loc_fecon loc_fconnec loc_connec loc_luck
global int loc_eff loc_edu loc_hard loc_intel loc_endow
tab raw_qn506 loc_luck if ok_s3==1, missing nolabel
tab raw_qn504 loc_endow if ok_s3==1, missing nolabel
tempname HA
postfile `HA' str24 y str12 stat double(value k N) using "$data/res_x44_a.dta", replace
foreach g in ext int all {
    if "`g'"=="ext" {
        local items $ext
        local cnd n_ext==5
    }
    if "`g'"=="int" {
        local items $int
        local cnd n_int==5
    }
    if "`g'"=="all" {
        local items $ext $int
        local cnd n_ext==5 & n_int==5
    }
    qui count if ok_s3==1 & `cnd'
    local n = r(N)
    alpha `items' if ok_s3==1 & `cnd', asis casewise item
    local al = r(alpha)
    local k = r(k)
    assert `k'==`: word count `items''
    post `HA' ("`g'") ("alpha") (`al') (`k') (`n')
}
* correlation of the two scale scores
corr ext_m3 int_m3 if ok_s3==1
post `HA' ("ext_m3_int_m3") ("corr") (r(rho)) (2) (r(N))
postclose `HA'
preserve
use "$data/res_x44_a.dta", clear
assert _N==3+1
export delimited using "$tab/res_x44_a.csv", replace
list, noobs abbreviate(12) sep(0)
restore

log close
