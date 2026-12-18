"""Descriptive tables computed in Python, and q-values for the statement-level estimates.

Three steps, run in this order by main():
  baseline_agreement()      agreement with each statement and each scale by exposure group
                            Reads data/analysis.dta; writes output/tables/desc_x25_baseline.csv
                            (Table 5, text of Section 4)
  agreement_by_schooling()  agreement by years of schooling
                            Reads data/analysis.dta; writes output/tables/desc_x29_acq_by_edu.csv
                            (Table 7)
  qvalues_items()           Benjamini-Hochberg q-values for the ten statement-level estimates
                            Reads output/tables/res_x34_d1.csv (do/05_mechanisms.do); writes
                            output/tables/res_x34_d1_q.csv (Appendix Table A4)

Estimation sample ok_s1 (16,248). Every statement is coded in the agreement direction
(1 strongly disagree ... 5 strongly agree; "don't know" missing).
Run from the package root, after the Stata programs:  python -I python/descriptives.py
"""
import pandas as pd
from statsmodels.stats.multitest import multipletests

T = "output/tables/"
EXT = ["loc_fsocs", "loc_fecon", "loc_fconnec", "loc_connec", "loc_luck"]
INT = ["loc_eff", "loc_edu", "loc_hard", "loc_intel", "loc_endow"]


def baseline_agreement():
    """Agreement with each statement and each scale, by exposure group (Table 5).

    Groups: cohorts born 1977 or earlier (pre, not exposed to the 1993 drive), born 1986 or later
    (post, fully exposed), and all. Columns: N (respondents who answered), mean (1-5), share_agree
    (agree or strongly agree), share_strong (strongly agree), sd (scale rows only). Scale rows
    (var = scale_m3): respondents who answered at least three of the five statements; mean = mean of
    the scale score, share_agree = mean over respondents of the share of answered statements agreed
    with.
    """
    d = pd.read_stata("data/analysis.dta", columns=EXT + INT + ["ok_s1", "birthy"], convert_categoricals=False)
    d = d[d.ok_s1 == 1]
    assert len(d) == 16248
    rows = []
    for grp, sub in [("pre", d[d.birthy <= 1977]), ("post", d[d.birthy >= 1986]), ("all", d)]:
        for scale, items in [("external", EXT), ("internal", INT)]:
            for v in items:
                x = sub[v].dropna()
                rows.append(dict(group=grp, scale=scale, var=v, N=len(x), mean=x.mean(), share_agree=(x >= 4).mean(),
                                 share_strong=(x == 5).mean()))
            n = sub[items].notna().sum(axis=1)
            m = sub[items].mean(axis=1)[n >= 3]
            ag = (sub[items] >= 4).where(sub[items].notna()).mean(axis=1)[n >= 3]
            rows.append(dict(group=grp, scale=scale, var="scale_m3", N=len(m), mean=m.mean(), share_agree=ag.mean(),
                             share_strong=float("nan"), sd=m.std()))
    out = pd.DataFrame(rows)
    out.to_csv(T + "desc_x25_baseline.csv", index=False)
    print(out.round(3).to_string())


def agreement_by_schooling():
    """Agreement with the ten statements by years of schooling (Table 7).

    For each respondent: share of the answered external statements agreed with (agree or strongly
    agree), the same for the internal statements, and for all ten. Averages by years of schooling
    (0, 1-6, 7-9, 10-12, 13+), for all respondents and for cohorts born 1977 or earlier (pre); plus
    the correlation of each share with years of schooling.
    """
    d = pd.read_stata("data/analysis.dta", columns=EXT + INT + ["ok_s1", "birthy", "eduy"], convert_categoricals=False)
    d = d[d.ok_s1 == 1].copy()
    assert len(d) == 16248
    ae = (d[EXT] >= 4).where(d[EXT].notna())
    ai = (d[INT] >= 4).where(d[INT].notna())
    d["agree_ext"] = ae.mean(axis=1)
    d["agree_int"] = ai.mean(axis=1)
    d["agree_all"] = pd.concat([ae, ai], axis=1).mean(axis=1)
    d["n_ans"] = d[EXT + INT].notna().sum(axis=1)
    d["level"] = pd.cut(d.eduy, [-1, 0, 6, 9, 12, 30], labels=["0", "1-6", "7-9", "10-12", "13+"])
    rows = []
    for grp, sub in [("all", d), ("pre", d[d.birthy <= 1977])]:
        for lv, s in sub.groupby("level", observed=True):
            rows.append(dict(group=grp, level=lv, N=len(s), agree_ext=s.agree_ext.mean(), agree_int=s.agree_int.mean(),
                             agree_all=s.agree_all.mean(), n_answered=s.n_ans.mean()))
        c = sub[["eduy", "agree_ext", "agree_int", "agree_all"]].corr().loc["eduy"]
        rows.append(dict(group=grp, level="corr_with_eduy", N=len(sub), agree_ext=c.agree_ext, agree_int=c.agree_int,
                         agree_all=c.agree_all, n_answered=float("nan")))
    out = pd.DataFrame(rows)
    out.to_csv(T + "desc_x29_acq_by_edu.csv", index=False)
    print(out.round(3).to_string())


def qvalues_items():
    """Benjamini-Hochberg q-values for the ten statement-level estimates (wild p), Appendix Table A4.

    Families: the five external statements, the five internal statements, and all ten together.
    """
    ext = ["i_fsocs", "i_fecon", "i_fconnec", "i_connec", "i_luck"]
    int_ = ["i_eff", "i_edu", "i_hard", "i_intel", "i_endow"]
    x = pd.read_csv(T + "res_x34_d1.csv")
    r = x.set_index("y").loc[ext + int_, ["b", "se", "wp", "N"]].copy()
    assert len(r) == 10
    assert r["wp"].notna().all()
    r["scale"] = ["external"] * 5 + ["internal"] * 5
    r["q_scale"] = float("nan")
    for g in (ext, int_):
        r.loc[g, "q_scale"] = multipletests(r.loc[g, "wp"], method="fdr_bh")[1]
    r["q_all"] = multipletests(r["wp"], method="fdr_bh")[1]
    r.reset_index().to_csv(T + "res_x34_d1_q.csv", index=False)
    print(r.round(3).to_string())


def main():
    baseline_agreement()
    agreement_by_schooling()
    qvalues_items()


if __name__ == "__main__":
    main()
