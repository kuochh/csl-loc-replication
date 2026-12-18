* 00_install.do - one-off installation of the user-written Stata packages (needs network access).
*   boottest   wild cluster bootstrap (Roodman et al.), used by every estimation program
*   summclust  effective number of clusters and cluster leverage (MacKinnon, Nielsen and Webb),
*              used by 04_robustness.do (Section 6.1)
* Run once from the package root:  stata-mp -b do do/00_install.do      -> log/00_install.log
include "do/00_setup.do"
cap log close
log using "$logd/00_install.log", replace text
foreach p in boottest summclust {
    cap which `p'
    if _rc cap noi ssc install `p', replace
}
* boottest ships a Mata library compiled with the newest Stata; recompile it locally so it runs
* under this Stata version (as recommended in the boottest documentation).
cap noi findfile boottest.mata
if !_rc {
    mata: mata clear
    cap noi do "`r(fn)'"
}
foreach p in boottest summclust {
    which `p'
}
about
log close
