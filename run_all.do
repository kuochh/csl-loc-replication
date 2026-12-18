* run_all.do - runs the whole package in order: data construction, estimation, then the Python steps
* (descriptive tables and q-values; the numbers, tables and figure data of the paper).
*
*   cd /path/to/replication
*   stata-mp -b do run_all.do                      full run (about 2 to 2.5 hours)
*   stata-mp -b do run_all.do full /path/to/python  same, naming the Python interpreter
*   stata-mp -b do run_all.do quick                test run: 99 bootstrap replications, 20 placebo
*                                                  draws, tables to output/quick/tables, no Python steps
*
* Before the first run: put the data in raw/ (README.md, "Data") and run do/00_install.do once.
* Python 3 with pandas, numpy and statsmodels is called as "python3" unless an interpreter is given
* as the second argument or in global PYTHON. Each Stata program writes its own log to log/.
args mode py
if !inlist("`mode'", "", "full", "quick") {
    di as err `"run_all.do: unknown mode "`mode'" (use full or quick)"'
    exit 198
}
global QUICK = cond("`mode'"=="quick", "1", "0")
if `"`py'"'!="" global PYTHON `"`py'"'
if `"$PYTHON"'=="" global PYTHON "python3"
di as txt "run_all.do started: $S_DATE $S_TIME   quick = $QUICK"

* Stata: one program per part of the paper, in this order
do "do/01_data.do"              // raw data -> data/analysis.dta
do "do/02_descriptives.do"      // Section 2, Appendix A: descriptive statistics
do "do/03_main_results.do"      // Section 1.1 (two start dates), Section 4 (main results)
do "do/04_robustness.do"        // Section 6 and its appendix tables (includes the placebo simulation)
do "do/05_mechanisms.do"        // Section 5 and its appendix tables
do "do/06_heterogeneity.do"     // Section 7 and the appendix on the situation in 2010

* Python steps (skipped in the test run): each output is erased first and must exist afterwards
*   python/descriptives.py   Tables 5 and 7, q-values of Appendix Table A4
*   python/paper_tables.py   numbers, tables and figure data of the paper (output/paper/)
if "$QUICK"=="0" {
    local OUT_descriptives output/tables/desc_x25_baseline.csv output/tables/desc_x29_acq_by_edu.csv output/tables/res_x34_d1_q.csv
    local OUT_paper_tables output/paper/numbers.tex
    foreach s in descriptives paper_tables {
        foreach f of local OUT_`s' {
            cap erase "`f'"
        }
        di as txt "---- python/`s'.py"
        shell $PYTHON -I python/`s'.py
        foreach f of local OUT_`s' {
            confirm file "`f'"
        }
    }
}
di as txt "run_all.do finished: $S_DATE $S_TIME"
