* 05_mechanisms.do - Section 5 ("don't know" answers and the habit of agreeing) and the appendix tables that
* supplement it.
*   5.1 Whether people answer          "don't know" in other question blocks; reasons for "don't
*                                      know" (the count itself: res_x21.csv, 03_main_results.do)
*   5.2 Agreeing regardless of content where the answers moved; equal-loading decomposition
*                                      (agreement by schooling, Table 7: python/descriptives.py)
*   5.3 What this means                interviewer-rated comprehension
*   Appendix                           effects on each statement; assumed scores for respondents
*                                      without a scale score
*   Reads   data/analysis.dta, raw/cfps2010/cfps2010adult_202008.dta
*   Writes  output/tables/res_x44_b.csv, res_x44_b2.csv, res_x34_d4.csv, res_x30.csv, res_x42.csv,
*           res_x34_d1.csv, res_x34_d3.csv
*   Log     log/05_mechanisms.log
* Paper: Tables 6 and 8; Appendix Tables A4, A5, A6, A7; text of Section 5.
* Each block starts from the analysis file and is self-contained.
* Run time: about 5 minutes (full run).
include "do/00_setup.do"
cap log close
log using "$logd/05_mechanisms.log", replace text

*===================================================================================================
*=== 5.1 Whether people answer ===
* Produces the "don't know" reasons and other-block rows of Table 6 and the text of Section 5.1.
* Specification ladder C1-C4 (LADDER in 00_setup.do), province clustering, wild cluster bootstrap.
*   res_x44_b   number of "don't know" answers in other blocks: M5 (importance of life goals), M4
*               and K8 (self-ratings), N4 (rating of the county government), M7 (the three other
*               agree/disagree statements of the M7 block); the ten-statement count n_dk as a
*               reference
*   res_x44_b2  number of the ten statements answered "don't know" because the respondent did not
*               want to answer / did not understand the question / really did not know
*   Reads   data/analysis.dta, raw/cfps2010/cfps2010adult_202008.dta
*   Writes  output/tables/res_x44_b.csv, res_x44_b2.csv
*
* Codes (CFPS 2010 adult file, value labels and questionnaire): M5 qm501-qm510 (card 1-5), M4
* qm401-qm404 and K8 qk801-qk804 (self-ratings 1-5), N4 qn4 (1-5): no "don't know" option is
* printed; the CAPI codes are -1 don't know, -2 refused, -8 not applicable. "Don't know" = -1;
* refusals (-2) are not counted. Nobody answered "don't know" in M5, so its count is zero for
* everyone and is not estimated (rows posted with b missing). M7 qm701-qm703: codes as the ten
* statements, "don't know" = 6. Reasons qn5081-qn5087 (N501-N507), qm7084, qm7085, qm7087 (M704,
* M705, M707): asked only after a "don't know"; 1 did not want to answer, 3 did not understand the
* question, 5 really does not know; -1 in two cases.
*===================================================================================================
*---------------- raw CFPS 2010 adult items ----------------
global B_M5 qm501 qm502 qm503 qm504 qm505 qm506 qm507 qm508 qm509 qm510
global B_M4 qm401 qm402 qm403 qm404
global B_K8 qk801 qk802 qk803 qk804
global B_N4 qn4
global B_M7 qm701 qm702 qm703
global WHY  qn5081 qn5082 qn5083 qn5084 qn5085 qn5086 qn5087 qm7084 qm7085 qm7087
use pid $B_M5 $B_M4 $B_K8 $B_N4 $B_M7 $WHY using "$raw/cfps2010/cfps2010adult_202008.dta", clear
isid pid
assert _N==33598
foreach v in $B_M5 $B_M4 $B_K8 $B_N4 $B_M7 $WHY {
    di as res "==== `v': `: variable label `v''   (full adult file)"
    tab `v', missing nolabel
    local L : value label `v'
    if "`L'"!="" label list `L'
}
foreach v in $B_M5 $B_M4 $B_K8 $B_N4 $B_M7 $WHY {
    rename `v' r_`v'
}
tempfile rawq
save `rawq'

use "$data/analysis.dta", clear
merge 1:1 pid using `rawq', keep(master match)
assert _merge==3 if ok_s3==1
drop _merge
CHECKMAIN
* the reference rows (n_dk, C1-C4) must reproduce res_x21.csv
qui regress n_dk camp_i93 $CTL $FE1 if ok_s3==1, vce(cluster prov)
assert abs(_b[camp_i93] - (-1.745)) < 2e-3
qui regress n_dk camp_i93 tr_i93 $CTL $FE2 if ok_s3==1, vce(cluster prov)
assert abs(_b[camp_i93] - (-2.300)) < 2e-3
qui regress n_dk camp_i93 $CTL $FE2 i.prov#c.byc if ok_s3==1, vce(cluster prov)
assert abs(_b[camp_i93] - (-2.414)) < 2e-3

foreach it in b b2 {
    tempname H`it'
    postfile `H`it'' str16 y str16 grp str8 col double(b se p wp wlo whi N mean) using "$data/res_x44_`it'.dta", replace
}

*---------------- "don't know" in other question blocks (res_x44_b) ----------------
foreach v in $B_M5 $B_M4 $B_K8 $B_N4 $B_M7 {
    di as res "==== r_`v' (ok_s3==1)"
    tab r_`v' if ok_s3==1, missing nolabel
}
* count of "don't know" per block; missing when the block was not asked (every item -8 / missing)
foreach bl in M5 M4 K8 N4 M7 {
    local L
    foreach v in ${B_`bl'} {
        local L `L' r_`v'
    }
    local nit : word count `L'
    local dkc = cond("`bl'"=="M7", 6, -1)
    egen byte na_`bl' = anycount(`L'), values(-8)
    egen byte nm_`bl' = rowmiss(`L')
    egen byte dk_`bl' = anycount(`L'), values(`dkc')
    replace dk_`bl' = . if na_`bl' + nm_`bl'==`nit'
    egen byte rf_`bl' = anycount(`L'), values(-2)
    di as res "block `bl' (`nit' items; don't know = `dkc'): not asked / don't know / refused, ok_s3==1"
    tab na_`bl' if ok_s3==1, missing
    tab dk_`bl' if ok_s3==1, missing
    tab rf_`bl' if ok_s3==1, missing
}
* M5: nobody answered "don't know" -> the outcome is constant; not estimable
qui count if ok_s3==1 & dk_M5>0 & dk_M5<.
assert r(N)==0
* M7 count equals hold_dk of the analysis file where the block was asked
assert dk_M7==hold_dk if ok_s3==1 & dk_M7<.
foreach r in "M5_goals|dk_M5" "M4_selfeval|dk_M4" "K8_selfrating|dk_K8" "N4_govt|dk_N4" "M7_holdout|dk_M7" "ten_items_ref|n_dk" {
    tokenize "`r'", parse("|")
    if "`1'"=="M5_goals" {
        qui count if ok_s3==1 & dk_M5<.
        local n = r(N)
        qui su dk_M5 if ok_s3==1
        local m = r(mean)
        foreach c in C1 C2 C3 C4 {
            post `Hb' ("dk_M5") ("M5_goals") ("`c'") (.) (.) (.) (.) (.) (.) (`n') (`m')
        }
        di as txt "  M5: not estimable (no don't know answers); N = `n', mean = `m'"
        continue
    }
    LADDER, h(`Hb') y(`3') g(`1')
}

*---------------- reasons for "don't know" on the ten statements (res_x44_b2) ----------------
foreach v of global WHY {
    assert r_`v'==`v' if ok_s3==1
}
local RW
foreach v of global WHY {
    local RW `RW' r_`v'
}
egen byte dkr_refuse  = anycount(`RW'), values(1)
egen byte dkr_nounder = anycount(`RW'), values(3)
egen byte dkr_really  = anycount(`RW'), values(5)
egen byte dkr_m1      = anycount(`RW'), values(-1)
assert dkr_refuse + dkr_nounder + dkr_really + dkr_m1 == n_dk if ok_s3==1
su n_dk dkr_refuse dkr_nounder dkr_really dkr_m1 if ok_s3==1
foreach y in dkr_refuse dkr_nounder dkr_really {
    LADDER, h(`Hb2') y(`y') g(ten_items)
}

*---------------- export ----------------
foreach it in b b2 {
    postclose `H`it''
}
local nb  = 6*4
local nb2 = 3*4
foreach it in b b2 {
    use "$data/res_x44_`it'.dta", clear
    di as txt "res_x44_`it': " _N " rows (expected `n`it'')"
    assert _N==`n`it''
    assert wp<. if b<.
    assert b<. if grp!="M5_goals"
    assert b==. if grp=="M5_goals"
    export delimited using "$tab/res_x44_`it'.csv", replace
    list, noobs abbreviate(12) sep(4)
}
* the reference rows reproduce res_x21.csv (n_dk, intensity1993, four columns)
use "$data/res_x44_b.dta", clear
keep if grp=="ten_items_ref"
assert abs(b - (-1.74481989517898)) < 1e-6 if col=="C1"
assert abs(b - (-2.466838683225921)) < 1e-6 if col=="C2"
assert abs(b - (-2.300267068927744)) < 1e-6 if col=="C3"
assert abs(b - (-2.413502852634837)) < 1e-6 if col=="C4"

*===================================================================================================
*=== 5.2 Agreeing regardless of content: where the answers moved ===
* Produces Table 8.
* Number of the five external and of the five internal statements given each answer (strongly
* disagree, disagree, neither, agree, strongly agree, don't know or no answer), from the raw codes.
* Main specification (C2).
*   Writes  output/tables/res_x34_d4.csv
* Raw codes (value label of qn501 etc.): 1 strongly disagree, 2 disagree, 3 agree, 4 strongly agree,
* 5 neither (volunteered), 6 don't know, -8 not applicable.
*===================================================================================================
use "$data/analysis.dta", clear

tempname Hd4
postfile `Hd4' str16 y str16 grp str16 col double(b se p wp wlo whi N) using "$data/res_x34_d4.dta", replace
foreach v of varlist raw_q* {
    tab `v' if ok_s3==1, missing
    tab `v' if ok_s3==1, missing nolabel
    label list `: value label `v''
}
local rext raw_qn501 raw_qn502 raw_qn506 raw_qn507 raw_qm707
local rint raw_qn503 raw_qn504 raw_qn505 raw_qm704 raw_qm705
foreach g in ext int {
    egen byte `g'_o_sd = anycount(`r`g''), values(1)
    egen byte `g'_o_d  = anycount(`r`g''), values(2)
    egen byte `g'_o_n  = anycount(`r`g''), values(5)
    egen byte `g'_o_a  = anycount(`r`g''), values(3)
    egen byte `g'_o_sa = anycount(`r`g''), values(4)
    gen  byte `g'_o_dk = 5 - `g'_o_sd - `g'_o_d - `g'_o_n - `g'_o_a - `g'_o_sa
    assert inrange(`g'_o_dk, 0, 5)
    * consistency with the four-category counts of the analysis file
    assert `g'_o_sd + `g'_o_d == `g'_dis
    assert `g'_o_a + `g'_o_sa == `g'_agree
    assert `g'_o_n == `g'_neu
    assert `g'_o_dk == `g'_dk
    su `g'_o_* if ok_s3==1
    foreach o in sd d n a sa dk {
        qui regress `g'_o_`o' camp_i93 $CTL $FE2 if ok_s3==1, vce(cluster prov)
        PZ, h(`Hd4') y(`g'_o_`o') g(`g') c(C2) z(camp_i93)
    }
}
postclose `Hd4'
use "$data/res_x34_d4.dta", clear
assert _N==12
assert wp<.
export delimited using "$tab/res_x34_d4.csv", replace
list, noobs abbreviate(12) sep(0)

*===================================================================================================
*=== 5.2 Agreeing regardless of content: equal-loading decomposition (Appendix Table A6) ===
* Produces Appendix Table A6.
* Equal-loading decomposition of the external-scale coefficient in raw units (1-5 points). Both
* scales in the agreement direction:
*     acq_raw = int + ext            (acquiescence: agreement with both kinds of statement)
*     net_raw = (int - ext)/2        (net position)
*   so that ext = acq/2 - net and int = acq/2 + net, coefficient by coefficient.
* Sample: respondents with both scale scores. Columns C2 and C3.
*   Writes  output/tables/res_x30.csv
*===================================================================================================
use "$data/analysis.dta", clear

gen byte both = !missing(ext_m3_raw, int_m3_raw) & ok_s3==1
gen double net_raw = (int_m3_raw - ext_m3_raw)/2
gen double acq_raw = int_m3_raw + ext_m3_raw
su ext_m3_raw int_m3_raw net_raw acq_raw if both==1
tempname H
postfile `H' str12 y str4 col double(b se p wp wlo whi N) using "$data/res_x30.dta", replace
foreach c in C2 C3 {
    local tr = cond("`c'"=="C3", "tr_i93", "")
    foreach y in ext_m3_raw int_m3_raw net_raw acq_raw {
        qui regress `y' camp_i93 `tr' $CTL $FE2 if both==1, vce(cluster prov)
        local b_`y' = _b[camp_i93]
        local se = _se[camp_i93]
        local p = 2*ttail(e(N_clust)-1, abs(_b[camp_i93]/`se'))
        local N = e(N)
        BT camp_i93
        post `H' ("`y'") ("`c'") (`b_`y'') (`se') (`p') (r(p)) (r(lo)) (r(hi)) (`N')
    }
    assert abs(`b_ext_m3_raw' - (0.5*`b_acq_raw' - `b_net_raw')) < 1e-8
    assert abs(`b_int_m3_raw' - (0.5*`b_acq_raw' + `b_net_raw')) < 1e-8
}
postclose `H'
use "$data/res_x30.dta", clear
assert _N==8
export delimited using "$tab/res_x30.csv", replace
list, noobs abbreviate(12) sep(4)

*===================================================================================================
*=== 5.3 What this means: interviewer-rated comprehension (Appendix Table A5) ===
* Produces Appendix Table A5 and the comprehension results in the text of Sections 5.1 and 5.3.
* Interviewer-rated comprehension (comp, 1-7; comp_std standardised in s0), main specification (C2),
* province clustering, wild cluster bootstrap.
*   a  comp_std as the outcome, C2 and C3
*   b  external scale, internal scale and n_dk with and without comp_std as a control, same sample
*   c  external scale by comprehension above / at or below the sample median, and the difference
*      from a model in which every control and fixed effect is interacted with the group
*   Writes  output/tables/res_x42.csv
*===================================================================================================
use "$data/analysis.dta", clear

gen double camp_i = camp*intensity1993
gen double tr_i = (birthy - 1978)*intensity1993
qui regress ext_m3 camp_i $CTL $FE2 if ok_s3==1, vce(cluster prov)
assert abs(_b[camp_i] - (-1.0149)) < 5e-4
tab comp if ok_s3==1, missing
qui su comp if ok_s3==1, detail
local med = r(p50)
di as txt "median comp = `med'"
gen byte chi = comp>`med' if comp<.
tab chi if ok_s3==1, missing

tempname H
postfile `H' str12 y str14 model str10 term double(b se p wp wlo whi N) using "$data/res_x42.dta", replace
cap program drop PST
program PST
    args H y model term z
    local b = _b[`z']
    local se = _se[`z']
    assert `se'>0 & `se'<.
    local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
    boottest `z', reps($REPS) seed($BSEED) weight(rademacher) nograph
    matrix CI = r(CI)
    post `H' ("`y'") ("`model'") ("`term'") (`b') (`se') (`p') (r(p)) (CI[1,1]) (CI[rowsof(CI),2]) (e(N))
end
* (a)
qui regress comp_std camp_i $CTL $FE2 if ok_s3==1, vce(cluster prov)
PST `H' comp_std a_C2 camp_i camp_i
qui regress comp_std camp_i tr_i $CTL $FE2 if ok_s3==1, vce(cluster prov)
PST `H' comp_std a_C3 camp_i camp_i
* (b)
foreach y in ext_m3 int_m3 n_dk {
    qui regress `y' camp_i $CTL $FE2 if ok_s3==1 & comp_std<., vce(cluster prov)
    PST `H' `y' b_without camp_i camp_i
    qui regress `y' camp_i comp_std $CTL $FE2 if ok_s3==1, vce(cluster prov)
    PST `H' `y' b_with camp_i camp_i
    PST `H' `y' b_with comp_std comp_std
}
* (c)
forvalues g = 0/1 {
    qui regress ext_m3 camp_i $CTL $FE2 if ok_s3==1 & chi==`g', vce(cluster prov)
    PST `H' ext_m3 c_chi`g' camp_i camp_i
}
gen double camp_i_hi = camp_i*chi
qui regress ext_m3 camp_i camp_i_hi i.chi#c.(gender minor farmage12 hh_sibling hh_faway hh_maway hh_firstborn hh_fcpc hh_mcpc) ///
    i.chi#i.fedu_c i.chi#i.medu_c i.chi#i.birthy i.chi#i.birthq i.chi#i.prov i.chi#i.region#i.birthy if ok_s3==1 & chi<., vce(cluster prov)
PST `H' ext_m3 c_diff hi_minus_lo camp_i_hi
postclose `H'
use "$data/res_x42.dta", clear
assert _N==2+9+3
export delimited using "$tab/res_x42.csv", replace
list, noobs sep(0)

*===================================================================================================
*=== Appendix: effects on individual statements (Appendix Table A4) ===
* Produces Appendix Table A4 (coefficients; the Benjamini-Hochberg q-values are computed afterwards
* by python/descriptives.py) and the statement-level results in the text of Section 5.
* Each statement (1-5, agreement direction) standardised in s0, respondents who answered it; main
* specification (C2).
*   Writes  output/tables/res_x34_d1.csv
*===================================================================================================
use "$data/analysis.dta", clear

global ext loc_fsocs loc_fecon loc_fconnec loc_connec loc_luck
global int loc_eff loc_edu loc_hard loc_intel loc_endow
tempname Hd1
postfile `Hd1' str16 y str16 grp str16 col double(b se p wp wlo whi N) using "$data/res_x34_d1.dta", replace
foreach v in $ext $int {
    assert inlist(`v', 1, 2, 3, 4, 5) | missing(`v')
    local s = substr("`v'", 5, .)
    egen double i_`s' = std(`v') if s0==1
}
foreach v in $ext $int {
    local s = substr("`v'", 5, .)
    local sc = cond(strpos("$ext", "`v'")>0, "external", "internal")
    qui regress i_`s' camp_i93 $CTL $FE2 if ok_s3==1, vce(cluster prov)
    PZ, h(`Hd1') y(i_`s') g(`sc') c(C2) z(camp_i93)
}
postclose `Hd1'
use "$data/res_x34_d1.dta", clear
assert _N==10
assert wp<.
export delimited using "$tab/res_x34_d1.csv", replace
list, noobs abbreviate(12) sep(0)

*===================================================================================================
*=== Appendix: respondents without a scale score (Appendix Table A7) ===
* Produces Appendix Table A7 and the range quoted in Section 5.1.
* Each respondent without a scale score is given an assumed score of 0.5 or 0.25 SD below (m050,
* m025) or above (p025, p050) the mean of the respondents who answered, on the scale as coded
* (agreement direction), and the main specification (C2) is re-estimated on all 16,248 respondents.
*   Writes  output/tables/res_x34_d3.csv
*===================================================================================================
use "$data/analysis.dta", clear

tempname Hd3
postfile `Hd3' str16 y str16 grp str16 col double(b se p wp wlo whi N) using "$data/res_x34_d3.dta", replace
foreach g in ext int {
    qui su `g'_m3 if ok_s3==1
    local m = r(mean)
    local s = r(sd)
    di as txt "`g'_m3 observed in sample: mean " %9.6f `m' "  sd " %9.6f `s' "  N " r(N)
    foreach k in m050 m025 p025 p050 {
        local f = cond(substr("`k'",1,1)=="m", -1, 1)*real(substr("`k'", 2, .))/100
        gen double `g'_b`k' = `g'_m3
        replace `g'_b`k' = `m' + `f'*`s' if ok_s3==1 & missing(`g'_m3)
        qui count if ok_s3==1 & missing(`g'_b`k')
        assert r(N)==0
        qui regress `g'_b`k' camp_i93 $CTL $FE2 if ok_s3==1, vce(cluster prov)
        assert e(N)==16248
        PZ, h(`Hd3') y(`g'_m3) g(impute_`k') c(C2) z(camp_i93)
    }
}
postclose `Hd3'
use "$data/res_x34_d3.dta", clear
assert _N==8
assert wp<.
export delimited using "$tab/res_x34_d3.csv", replace
list, noobs abbreviate(12) sep(0)

log close
