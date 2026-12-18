* 00_setup.do - paths, seed, bootstrap settings, the specification of the main regressions and the
* helper programs shared by the estimation programs. Included at the top of every program in do/;
* produces no output.
*
* Run every program from the package root (the folder that holds run_all.do):
*     cd /path/to/replication
*     stata-mp -b do run_all.do                  whole package
*     stata-mp -b do do/03_main_results.do       one program (01_data.do must have run)
* $root is the working directory unless it is defined before this file runs, e.g.
*     global root "/path/to/replication"
* Paths derived from $root:
*     $raw   raw/             CFPS and IPUMS files supplied by the user (README.md, "Data")
*     $data  data/            derived individual-level files (not distributed)
*     $tab   output/tables/   result tables (CSV, aggregates only)
*     $logd  log/             one log per program
*
* Test mode: with  global QUICK 1  (set by "run_all.do quick") the wild cluster bootstrap uses 99
* instead of 9,999 replications, the placebo simulation 20 instead of 1,000 draws, and the result
* tables go to output/quick/tables/. Use it only to check that the code runs.
version 17
clear all
set more off
set varabbrev off
if `"$root"'=="" global root `"`c(pwd)'"'
capture confirm file `"$root/run_all.do"'
if _rc {
    di as err `"00_setup.do: \$root = "$root" is not the replication folder."'
    di as err "Start Stata in the folder that contains run_all.do, or set global root first."
    exit 601
}
global raw  "$root/raw"
global data "$root/data"
global tab  "$root/output/tables"
global logd "$root/log"
global REPS 9999
global BSEED 20261215
global PLACEBO_DRAWS 1000
if "$QUICK"=="1" {
    global REPS 99
    global PLACEBO_DRAWS 20
    global tab "$root/output/quick/tables"
}
foreach d in data log output output/tables {
    cap mkdir "$root/`d'"
}
if "$QUICK"=="1" {
    cap mkdir "$root/output/quick"
    cap mkdir "$root/output/quick/tables"
}
set seed 20261215

*====================================================================================================
* Specification and shared programs
*====================================================================================================
* Main specification: outcome on exposure to the 1993 drive x Intensity (camp_i93, built in
* 01_data.do), the predetermined controls $CTL and the fixed effects $FE2; sample ok_s3 (16,248
* respondents); standard errors clustered by province (25 clusters, p-values from t with G-1 degrees
* of freedom); wild cluster bootstrap (boottest, Rademacher weights, $REPS replications, seed $BSEED)
* for p-values and 95% intervals. Every boottest call sets seed($BSEED) itself, so each result does
* not depend on what ran before it.
* Specification ladder used in several tables:
*   C1  $CTL $FE1                      (no region x birth-year fixed effects)
*   C2  $CTL $FE2                      (baseline)
*   C3  C2 + tr_i93                    (+ Intensity x linear birth-year trend)
*   C4  C2 + i.prov#c.byc              (+ province-specific linear birth-year trends)

global CTL gender minor farmage12 i.fedu_c i.medu_c hh_sibling hh_faway hh_maway hh_firstborn hh_fcpc hh_mcpc
global FE1 i.birthy i.birthq i.prov
global FE2 i.birthy i.birthq i.prov i.region#i.birthy
global X_S3 $CTL $FE2
global Y9 dedu9 eduy wordtest mathtest n_dk has_ext_m3 has_int_m3 ext_m3 int_m3

* BT coef [, ar]: wild cluster bootstrap on the current estimates; returns r(p), r(lo), r(hi), r(n)
* (with ar: Anderson-Rubin test and interval after ivregress).
cap program drop BT
program BT, rclass
    syntax anything [, ar WEIGHT(string)]
    if "`weight'"=="" local weight rademacher
    tempname C
    cap boottest `anything', reps($REPS) seed($BSEED) weight(`weight') nograph `ar'
    if _rc {
        return scalar p = .
        return scalar lo = .
        return scalar hi = .
        return scalar n = .
        exit
    }
    return scalar p = r(p)
    cap matrix `C' = r(CI)
    if _rc | colsof(`C')<2 {
        return scalar lo = .
        return scalar hi = .
        return scalar n = 0
        exit
    }
    local n = rowsof(`C')
    return scalar lo = `C'[1,1]
    return scalar hi = `C'[`n',2]
    return scalar n = `n'
end

* PZ, h() y() g() c() z() [noboot]: coefficient on z of the current regression, province-clustered
* SE and p (G-1 df), wild cluster bootstrap p and 95% interval (boottest), N; posted to postfile h
* with columns y grp col b se p wp wlo whi N.
cap program drop PZ
program PZ
    syntax , H(string) Y(string) G(string) C(string) Z(string) [NOBoot]
    local b = _b[`z']
    local se = _se[`z']
    assert `se'>0 & `se'<.
    local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
    local N = e(N)
    local wp = .
    local wlo = .
    local whi = .
    if "`noboot'"=="" {
        boottest `z', reps($REPS) seed($BSEED) weight(rademacher) nograph
        local wp = r(p)
        matrix CI = r(CI)
        local wlo = CI[1,1]
        local whi = CI[rowsof(CI),2]
    }
    post `h' ("`y'") ("`g'") ("`c'") (`b') (`se') (`p') (`wp') (`wlo') (`whi') (`N')
end

* PZM, h() y() g() c() z(): as PZ, and also the mean of the outcome in the estimation sample;
* posted with columns y grp col b se p wp wlo whi N mean.
cap program drop PZM
program PZM
    syntax , H(string) Y(string) G(string) C(string) Z(string)
    local b = _b[`z']
    local se = _se[`z']
    assert `se'>0 & `se'<.
    local p = 2*ttail(e(N_clust)-1, abs(`b'/`se'))
    local N = e(N)
    tempvar es
    gen byte `es' = e(sample)
    qui su `e(depvar)' if `es'==1
    local m = r(mean)
    boottest `z', reps($REPS) seed($BSEED) weight(rademacher) nograph
    local wp = r(p)
    matrix CI = r(CI)
    local wlo = CI[1,1]
    local whi = CI[rowsof(CI),2]
    post `h' ("`y'") ("`g'") ("`c'") (`b') (`se') (`p') (`wp') (`wlo') (`whi') (`N') (`m')
end

* LADDER, h() y() g() [ifc()]: columns C1-C4 for outcome y, posted with PZM
cap program drop LADDER
program LADDER
    syntax , H(string) Y(string) G(string) [IFc(string)]
    if "`ifc'"=="" local ifc 1
    qui regress `y' camp_i93 $CTL $FE1 if ok_s3==1 & (`ifc'), vce(cluster prov)
    PZM, h(`h') y(`y') g(`g') c(C1) z(camp_i93)
    qui regress `y' camp_i93 $CTL $FE2 if ok_s3==1 & (`ifc'), vce(cluster prov)
    PZM, h(`h') y(`y') g(`g') c(C2) z(camp_i93)
    qui regress `y' camp_i93 tr_i93 $CTL $FE2 if ok_s3==1 & (`ifc'), vce(cluster prov)
    PZM, h(`h') y(`y') g(`g') c(C3) z(camp_i93)
    qui regress `y' camp_i93 $CTL $FE2 i.prov#c.byc if ok_s3==1 & (`ifc'), vce(cluster prov)
    PZM, h(`h') y(`y') g(`g') c(C4) z(camp_i93)
    di as txt "  done: `y' (`g')"
end

* CHECKMAIN: the baseline coefficients of three outcomes, as a check that the analysis file and the
* specification are the ones behind the published tables (values from res_x21.csv).
cap program drop CHECKMAIN
program CHECKMAIN
    qui regress ext_m3 camp_i93 $CTL $FE2 if ok_s3==1, vce(cluster prov)
    di as txt "check ext_m3 C2: " %9.6f _b[camp_i93]
    assert abs(_b[camp_i93] - (-1.0149)) < 5e-4
    qui regress dedu9 camp_i93 $CTL $FE2 if ok_s3==1, vce(cluster prov)
    di as txt "check dedu9 C2: " %9.6f _b[camp_i93]
    assert abs(_b[camp_i93] - 0.8389) < 5e-4
    assert e(N)==16248
    qui regress n_dk camp_i93 $CTL $FE2 if ok_s3==1, vce(cluster prov)
    di as txt "check n_dk C2: " %9.6f _b[camp_i93]
    assert abs(_b[camp_i93] - (-2.4668)) < 5e-4
end
