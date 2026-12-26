"""Write the data behind the charts of the documentation site.

Reads the saved results (results/, not versioned) and writes one JSON file per chart to docs_site/assets/data/.
javascripts/charts.js draws them. The results are rebuilt by run_applications, run_br_app1, run_br_portfolio and
results/summary_v3/build_summary_v3.m for the Smets and Wouters (2007) applications, and by hetlearn.estimate and
hetlearn.run on the scenarios of scenarios/ijcb3/estimation/ and scenarios/as07/estimation/ for the estimations.
Only the standard library is used.

    python docs_site/build_chart_data.py            write every chart
    python docs_site/build_chart_data.py --check    compare with the files on disk, write nothing

Units: inflation and growth rates in % quarter on quarter, annualized; the policy rate in % a year; effects in
percentage points. Colors follow one rule on every chart: "data" realized data, "re" rational expectations,
"learn" the baseline learning economy, "alt" the variant a page is about.
"""
import csv
import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
RES = HERE.parent / "results"
SUM = RES / "summary_v3"
OUT = HERE / "assets" / "data"

ORIGIN, END, FIRST = "2022Q2", "2026Q2", "1966Q1"
ANNUAL = {"pinfobs": 4, "robs": 4, "dy": 4, "dc": 4}
NAME = {"pinfobs": "Inflation", "robs": "Policy rate", "dy": "Output growth"}
UNIT = {"pinfobs": "%, annualized", "robs": "% a year", "dy": "%, annualized, per capita"}
RE, LEARN = "Rational expectations", "Learning"


# ---------------------------------------------------------------------------------------------- reading
def q2i(q):
    return 4 * int(q[:4]) + int(q[-1]) - 1


def i2q(i):
    return f"{i // 4}Q{i % 4 + 1}"


def quarters(a, b):
    return [i2q(i) for i in range(q2i(a), q2i(b) + 1)]


HOR = quarters("2022Q3", END)


def rows(path):
    with open(path, newline="", encoding="utf-8-sig") as f:
        return list(csv.DictReader(f))


def num(s):
    try:
        x = float(s)
    except (TypeError, ValueError):
        return None
    return None if math.isnan(x) else x


_cache = {}


def table(path):
    if path not in _cache:
        _cache[path] = rows(path)
    return _cache[path]


def series(path, where, date="date", value="value"):
    """{quarter: value} of the rows of a long table that match `where`; an error if there are none."""
    out = {r[date]: num(r[value]) for r in table(path) if all(r[k] == v for k, v in where.items())}
    if not out:
        raise SystemExit(f"{path.name}: no rows for {where}")
    return out


def path_of(scenario, var):
    """A path in report units: the summary table, or the scenario's own folder for runs it does not hold."""
    t = SUM / "paths_long.csv"
    if any(r["scenario"] == scenario for r in table(t)):
        return series(t, {"scenario": scenario, "variable": var})
    f = RES / scenario / "observables.csv"
    return {r["date"]: None if num(r[var]) is None else ANNUAL[var] * num(r[var]) for r in table(f)}


def learning_of(scenario, field):
    t = SUM / "learning_long.csv"
    if any(r["scenario"] == scenario for r in table(t)):
        return series(t, {"scenario": scenario, "variable": "pinf", "field": field})
    return series(RES / scenario / "learning.csv", {"variable": "pinf", "field": field})


def cut(s, a, b, digits=3):
    """Values of s over a..b as a list; a missing quarter is null."""
    v = [s.get(q) for q in quarters(a, b)]
    if all(x is None for x in v):
        raise SystemExit(f"no values between {a} and {b}")
    return [None if x is None else round(x, digits) for x in v]


def mean(s, qs=HOR):
    return sum(s[q] for q in qs) / len(qs)


# --------------------------------------------------------------------------------------------- building
def line(key, label, s, a, b, style=None, digits=3):
    d = {"key": key, "label": label, "from": a, "v": cut(s, a, b, digits)}
    if style:
        d["style"] = style
    return d


def three(var, a="2018Q1", re="a1_re", le="a1_learn"):
    """Data, rational expectations and learning, the last two from the forecast origin."""
    return [line("data", "Data", path_of("data", var), a, END),
            line("re", RE, path_of(re, var), ORIGIN, END),
            line("learn", LEARN, path_of(le, var), ORIGIN, END)]


FORECAST = {"from": ORIGIN, "to": END, "label": "Forecast"}
LEGEND3 = [{"key": "data", "label": "Data"}, {"key": "re", "label": RE}, {"key": "learn", "label": LEARN}]


def app1():
    p = [{"id": "inflation", "title": NAME["pinfobs"], "unit": UNIT["pinfobs"], "y": [0, 10, 2], "lines": three("pinfobs")},
         {"id": "rate", "title": NAME["robs"], "unit": UNIT["robs"], "y": [0, 8, 2], "lines": three("robs")},
         {"id": "growth", "title": NAME["dy"], "unit": UNIT["dy"], "y": [-6, 8, 2], "lines": three("dy")},
         {"id": "share", "title": "Learners' share of inflation expectations", "unit": "share, end of quarter",
          "y": [0.4, 0.8, 0.1], "ref": [{"y": 0.5, "label": "Equal shares"}],
          "lines": [line("learn", "Learners' share", learning_of("a1_learn", "n2"), "2018Q1", END)]}]
    return {"kind": "lines", "x": ["2018Q1", END], "shade": FORECAST, "legend": LEGEND3, "panels": p}


def history():
    h = {f: learning_of("a6_smooth_learn", f) for f in ("n2", "beta_pinf")}
    f0 = {f: learning_of("a1_learn", f) for f in ("n2", "beta_pinf")}
    for f in h:                                    # the same history up to the origin
        if max(abs(h[f][q] - f0[f][q]) for q in quarters(FIRST, ORIGIN)) > 1e-9:
            raise SystemExit(f"history: {f} of a6_smooth_learn and a1_learn differ before {ORIGIN}")

    def panel(i, title, unit, f, y, ref):
        return {"id": i, "title": title, "unit": unit, "y": y, "ref": [ref], "lines": [
            line("learn", "On the data", h[f], FIRST, END),
            line("alt", f"Zero-shock forecast from {ORIGIN}", f0[f], ORIGIN, END)]}
    return {"kind": "lines", "x": [FIRST, END], "columns": 1, "mark": {"at": ORIGIN, "label": f"{ORIGIN} origin"},
            "legend": [{"key": "learn", "label": "Learning on the data"},
                       {"key": "alt", "label": f"Zero-shock forecast from {ORIGIN}"}],
            "panels": [panel("share", "Learners' share of inflation expectations", "share, end of quarter", "n2",
                             [0.2, 0.8, 0.2], {"y": 0.5, "label": "Equal shares"}),
                       panel("beta", "Learners' perceived persistence of inflation", "AR(1) coefficient", "beta_pinf",
                             [0.2, 1.2, 0.2], {"y": 1, "label": "Unit root"})]}


VARIANTS = [
    ("Gain", [("v4_const", "Constant gain, 0.05"), ("v4_decreasing", "Decreasing gain")]),
    ("Switching", [("v5_chi050", "Intensity of choice 0.5"), ("v5_chi225", "Intensity of choice 2.25"),
                   ("v5_omega075", "Memory 0.75"), ("v5_omega095", "Memory 0.95")]),
    ("Learners' model", [("v2_ar1nc", "AR(1) without constant"), ("v2_ar2", "AR(2)"),
                         ("v2_reg", "Regression on three variables"), ("v2_var3", "VAR(1), 3 variables"),
                         ("v2_var12", "VAR(1), 12 variables")]),
    ("RE agents", [("v1_mc_learn", "Model-consistent RE agents")]),
    ("Learning variables", [("v3_all_plm_alm", "All 12, both checks"), ("v3_all", "All 12, model check only")]),
]


def variants():
    base, re = mean(path_of("a1_learn", "pinfobs")), mean(path_of("a1_re", "pinfobs"))
    items = []
    for g, ids in VARIANTS:
        for sid, label in ids:
            items.append({"group": g, "label": label, "id": sid,
                          "v": [{"key": "alt", "label": "Average inflation", "v": round(mean(path_of(sid, "pinfobs")), 2)}]})
    return {"kind": "dots", "unit": "average inflation 2022Q3-2026Q2, % annualized", "x": [0, 16, 4],
            "ref": [{"x": round(re, 2), "label": RE, "key": "re"}, {"x": round(base, 2), "label": "Baseline", "key": "learn"}],
            "from_ref": 1, "items": items}


def small(var, sid, title, a=ORIGIN, y=None, base="a1_learn", label=None, unit=None, pid=None):
    """One panel: rational expectations, the baseline and one variant."""
    return {"id": pid or sid, "title": title, "unit": unit or UNIT[var], "y": y, "lines": [
        line("re", RE, path_of("a1_re", var), a, END), line("learn", "Baseline", path_of(base, var), a, END),
        line("alt", label or title, path_of(sid, var), a, END)]}


def legend_alt(label):
    return [{"key": "re", "label": RE}, {"key": "learn", "label": "Baseline learning"}, {"key": "alt", "label": label}]


def plm():
    sel = [("v2_ar1nc", "AR(1) without constant"), ("v2_ar2", "AR(2)"), ("v2_reg", "Regression on three variables"),
           ("v2_var3", "VAR(1), 3 variables"), ("v2_var12", "VAR(1), 12 variables")]
    return {"kind": "lines", "x": [ORIGIN, END], "columns": 3, "legend": legend_alt("Learners' model named in the panel"),
            "panels": [small("pinfobs", s, t, y=[0, 10, 5]) for s, t in sel]}


def replay():
    def panel(i, var, y):
        a = "2020Q4"
        return {"id": i, "title": NAME[var], "unit": UNIT[var], "y": y, "lines": [
            line("data", "Data", path_of("data", var), a, END), line("re", "RE replay", path_of("a2_re", var), ORIGIN, END),
            line("learn", "Learning replay", path_of("a2_learn", var), ORIGIN, END)]}
    d, r = path_of("data", "pinfobs"), path_of("a2_re", "pinfobs")
    if max(abs(d[q] - r[q]) for q in HOR) > 1e-9:
        raise SystemExit("replay: the RE replay does not reproduce the data")
    return {"kind": "lines", "x": ["2020Q4", END], "shade": {"from": ORIGIN, "to": END, "label": "Replay"},
            "legend": [{"key": "data", "label": "Data"}, {"key": "re", "label": "Replay, rational expectations"},
                       {"key": "learn", "label": "Replay, learning"}],
            "panels": [panel("inflation", "pinfobs", [0, 10, 2]), panel("rate", "robs", [0, 10, 2])]}


def policy():
    def s(exp, var, col):
        d = series(SUM / "app3_policy.csv", {"expectations": exp, "variable": var}, value=col)
        return {ORIGIN: 0.0, **d}

    def effect(i, title, unit, var, y, digits=3, both=True):
        ls = []
        for col, w in (("loose_minus_base", "looser"), ("tight_minus_base", "tighter")):
            if both:
                ls.append(line("re", f"RE, {w}", s("RE", var, col), ORIGIN, END, digits=digits))
            ls.append(line("learn", f"Learning, {w}", s("learning", var, col), ORIGIN, END, digits=digits))
        return {"id": i, "title": title, "unit": unit, "y": y, "lines": ls}
    asy = {"id": "asymmetry", "title": "Inflation: looser plus tighter", "unit": "percentage points, zero if symmetric",
           "y": [-0.02, 0.02, 0.01], "lines": [
               line("re", RE, s("RE", "pinfobs", "asymmetry"), ORIGIN, END, digits=5),
               line("learn", LEARN, s("learning", "pinfobs", "asymmetry"), ORIGIN, END, digits=5)]}
    return {"kind": "lines", "x": [ORIGIN, END], "shade": {"from": "2022Q3", "to": "2023Q2", "label": "Rate off the rule"},
            "legend": [{"key": "re", "label": RE}, {"key": "learn", "label": LEARN}],
            "panels": [effect("inflation", "Effect on inflation", "percentage points", "pinfobs", [-1, 1, 0.5]),
                       effect("growth", "Effect on output growth", "percentage points", "dy", [-2, 2, 1]),
                       effect("share", "Effect on the learners' share in force", "share", "n2_model_pinf",
                              [-0.04, 0.04, 0.02], digits=4, both=False), asy]}


def ramsey():
    runs = {("re", "rule"): "a4_rule_re", ("re", "ramsey"): "a4_ramsey_balanced_re_mc",
            ("learn", "rule"): "a4_rule_learn", ("learn", "ramsey"): "a4_ramsey_balanced_learn"}
    cols = [("inflation", "pinfobs", "Inflation", "%, annualized", [0, 12, 4]),
            ("gap", "ygap", "Output gap", "%", [-8, 4, 4]), ("rate", "robs", "Policy rate", "% a year", [0, 12, 4])]

    def get(sid, var):
        if var == "ygap":
            return series(SUM / "app4_targets_long.csv", {"scenario": sid, "target": "ygap"})
        return path_of(sid, var)
    panels = []
    for e, row in (("re", RE), ("learn", LEARN)):
        for i, var, title, unit, y in cols:
            panels.append({"id": f"{e}_{i}", "title": title, "unit": unit, "y": y, "row": row, "lines": [
                line(e, "Taylor rule", get(runs[(e, "rule")], var), HOR[0], END, style="solid"),
                line(e, "Ramsey policy", get(runs[(e, "ramsey")], var), HOR[0], END, style="dots")]})
    return {"kind": "lines", "x": [HOR[0], END], "columns": 3, "rows": True,
            "legend": [{"key": "ink", "label": "Taylor rule", "style": "solid"},
                       {"key": "ink", "label": "Ramsey policy", "style": "dots"}], "panels": panels}


WEIGHTS = [("balanced", "Balanced"), ("hawk", "Low weight on the output gap"),
           ("dove", "High weight on the output gap"), ("smooth", "Rate smoothing")]


def losses():
    def loss(w, e, p):
        r = [x for x in table(SUM / "app4_losses.csv") if x["weights"] == w and x["expectations"] == e
             and x["policy"] == p and x["horizon"] == "80"]
        return round(num(r[0]["total"]), 1)
    items = []
    for w, label in WEIGHTS:
        for key, e, el in (("re", "RE_model_consistent", RE), ("learn", "learning", LEARN)):
            items.append({"group": label, "label": el, "span": True, "v": [
                {"key": key, "label": "Taylor rule", "v": loss(w, e, "rule"), "style": "solid"},
                {"key": key, "label": "Ramsey policy", "v": loss(w, e, "ramsey"), "style": "ring"}]})
    return {"kind": "dots", "unit": "discounted loss over 80 quarters", "x": [0, 600, 100],
            "legend": [{"key": "ink", "label": "Taylor rule", "style": "solid", "mark": "dot"},
                       {"key": "ink", "label": "Ramsey policy", "style": "ring", "mark": "dot"}], "items": items}


def density():
    f = SUM / "app5_density.csv"

    def q(case, e, var, p):
        return series(f, {"case": case, "expectations": e, "variable": var, "quantile": p})
    panels = []
    for case, row in (("markup", "Mark-up shocks"), ("demand", "Demand shocks")):
        for i, var, y in (("inflation", "pinfobs", [-4, 20, 4]), ("growth", "dy", [-8, 12, 4])):
            bands, ls = [], []
            for key, e, lab in (("learn", "learning", LEARN), ("re", "RE", RE)):
                bands.append({"key": key, "label": f"{lab}, 90% band", "from": HOR[0],
                              "lo": cut(q(case, e, var, "0.05"), HOR[0], END), "hi": cut(q(case, e, var, "0.95"), HOR[0], END)})
                ls.append(line(key, f"{lab}, median", q(case, e, var, "0.5"), HOR[0], END))
            panels.append({"id": f"{case}_{i}", "title": NAME[var], "unit": UNIT[var], "y": y, "row": row,
                           "bands": bands, "lines": ls})
    return {"kind": "lines", "x": [HOR[0], END], "columns": 2, "rows": True,
            "legend": [{"key": "re", "label": f"{RE}: median"}, {"key": "re", "label": "90% band", "mark": "band"},
                       {"key": "learn", "label": f"{LEARN}: median"}, {"key": "learn", "label": "90% band", "mark": "band"}],
            "panels": panels}


def inversion():
    return {"kind": "lines", "x": [FIRST, END], "columns": 1, "mark": {"at": ORIGIN, "label": ORIGIN},
            "legend": [{"key": "learn", "label": "Learning on the RE-filtered history"},
                       {"key": "alt", "label": "History backed out with the learning model"}],
            "panels": [{"id": "share", "title": "Learners' share of inflation expectations", "unit": "share, end of quarter",
                        "y": [0, 1, 0.25], "ref": [{"y": 0.5, "label": "Equal shares"}], "lines": [
                            line("learn", "RE-filtered history", learning_of("a6_smooth_learn", "n2"), FIRST, END),
                            line("alt", "Backed out with learning", learning_of("a6_inv_learn", "n2"), FIRST, END)]}]}


PARTS = [("price_markup", "Price mark-up shocks"), ("demand", "Demand shocks"), ("monetary", "Monetary policy shocks"),
         ("supply", "Productivity shocks"), ("wage_markup", "Wage mark-up shocks"),
         ("intercept_channel", "Learners' moving means")]


def decomposition():
    f = SUM / "app6_decomp_long.csv"
    win = quarters("2021Q1", "2023Q4")

    def avg(case, comp):
        r = [x for x in table(f) if x["case"] == case and x["variable"] == "pinfobs" and x["component"] == comp]
        d = {x["date"]: num(x["value"]) for x in r}
        return round(sum(d[q] for q in win) / len(win), 2) if d else 0.0
    items = [{"label": label, "v": [{"key": "re", "label": "Rational expectations model", "v": avg("re_smooth", c)},
                                    {"key": "learn", "label": "Learning model", "v": avg("learn_inv", c)}]}
             for c, label in PARTS]
    return {"kind": "bars", "unit": "average contribution to inflation, 2021Q1-2023Q4, percentage points",
            "x": [-4, 8, 2], "legend": [{"key": "re", "label": "Rational expectations model", "mark": "bar"},
                                        {"key": "learn", "label": "Learning model", "mark": "bar"}], "items": items}


RULES = [("br05b_cd_learn", "Cognitive discounting"), ("br07_myopia_anchoring", "Myopia and anchoring"),
         ("br10_diagnostic", "Diagnostic expectations"), ("br19_target_believers", "Target believers"),
         ("br23_intercept_only", "Intercept-only learners"), ("br24_mean_only", "Mean-only learners"),
         ("br26_experience", "Experience-based gain"), ("br20_sample_autocorrelation", "Sample autocorrelation"),
         ("br25_kalman_filter", "Kalman-filter learning"), ("br28_social_learning", "Social learning"),
         ("br27_model_averaging", "Bayesian averaging"), ("br17_heuristics", "Four heuristics"),
         ("br01_level_k", "Level-k agents")]


def rules():
    def s(sid):
        d = series(RES / "br_portfolio" / "app1_paths.csv", {"variant": sid, "variable": "pinfobs"})
        d.setdefault(ORIGIN, path_of("a1_re", "pinfobs")[ORIGIN])
        return d
    panels = [{"id": sid, "title": t, "unit": UNIT["pinfobs"], "y": [0, 12, 4], "lines": [
        line("re", RE, s("a1_re"), ORIGIN, END), line("learn", "Baseline", s("a1_learn"), ORIGIN, END),
        line("alt", t, s(sid), ORIGIN, END)]} for sid, t in RULES]
    return {"kind": "lines", "x": [ORIGIN, END], "columns": 3, "legend": legend_alt("Rule named in the panel"),
            "panels": panels}


def rules_rmse():
    t = table(RES / "br_portfolio" / "rmse_long.csv")

    def rel(sid):
        r = [x for x in t if x["variant"] == sid and x["sample"] == "full" and x["variable"] == "pinfobs"]
        return round(num(r[0]["rel_re"]), 3)
    items = [{"label": "Baseline learning", "v": [{"key": "learn", "label": "Relative error", "v": rel("a1_learn")}]}]
    items += [{"label": lab, "v": [{"key": "alt", "label": "Relative error", "v": rel(sid)}]} for sid, lab in RULES]
    items.sort(key=lambda d: d["v"][0]["v"])
    return {"kind": "dots", "unit": "one-quarter-ahead inflation error relative to rational expectations, 1966Q1-2026Q2",
            "x": [0.7, 1.05, 0.1], "ref": [{"x": 1, "label": RE, "key": "re"}], "from_ref": 0, "digits": 2, "items": items}


def re_agents():
    p = small("pinfobs", "v1_mc_learn", "Inflation", y=[-4, 16, 4], label="Model-consistent RE agents", pid="inflation")
    p["lines"][1]["label"] = "Anchored RE agents (baseline)"
    return {"kind": "lines", "x": [ORIGIN, END], "columns": 1, "panels": [p],
            "legend": [{"key": "re", "label": "Every agent rational"}, {"key": "learn", "label": "Anchored RE agents (baseline)"},
                       {"key": "alt", "label": "Model-consistent RE agents"}]}


def gain():
    def b(sid):
        return learning_of(sid, "beta_pinf")
    return {"kind": "lines", "x": [FIRST, END], "columns": 1, "mark": {"at": ORIGIN, "label": f"{ORIGIN} origin"},
            "legend": [{"key": "learn", "label": "Endogenous gain (baseline)"}, {"key": "alt", "label": "Decreasing gain"}],
            "panels": [{"id": "beta", "title": "Learners' perceived persistence of inflation", "unit": "AR(1) coefficient",
                        "y": [0.2, 1.2, 0.2], "ref": [{"y": 1, "label": "Unit root"}], "lines": [
                            line("learn", "Endogenous gain", b("a1_learn"), FIRST, END),
                            line("alt", "Decreasing gain", b("v4_decreasing"), FIRST, END)]}]}


def switching():
    def panel(i, title, sid, lab):
        return {"id": i, "title": title, "unit": "learners' share, end of quarter", "y": [0.4, 0.8, 0.1],
                "ref": [{"y": 0.5, "label": "Equal shares"}], "lines": [
                    line("learn", "Baseline", learning_of("a1_learn", "n2"), "2018Q1", END),
                    line("alt", lab, learning_of(sid, "n2"), "2018Q1", END)]}
    return {"kind": "lines", "x": ["2018Q1", END], "shade": FORECAST, "columns": 2,
            "legend": [{"key": "learn", "label": "Baseline: intensity 2, memory 0.8"},
                       {"key": "alt", "label": "Value named in the panel"}],
            "panels": [panel("chi_low", "Intensity of choice 0.5", "v5_chi050", "Intensity 0.5"),
                       panel("omega_high", "Memory 0.95", "v5_omega095", "Memory 0.95")]}


def facility():
    a = small("pinfobs", "v3_all", "Check on the model only", y=[-5, 20, 5], label="All 12 variables learn")
    b = small("pinfobs", "v3_all_plm_alm", "Checks on the learners' models and the model", y=[-5, 20, 5],
              label="All 12 variables learn")
    return {"kind": "lines", "x": [ORIGIN, END], "columns": 2, "panels": [a, b],
            "legend": [{"key": "re", "label": RE}, {"key": "learn", "label": "Only inflation is learned (baseline)"},
                       {"key": "alt", "label": "All 12 forward-looking variables are learned"}]}


EVAL = [("e02_learn", "Baseline learning", "learn"), ("e03_learn_mc", "Model-consistent RE agents", "alt"),
        ("e04_learn_all_learners", "Learners only", "alt"), ("e05_ar2", "AR(2)", "alt"),
        ("e06_ar1nc", "AR(1) without constant", "alt"), ("e07_reg", "Regression on three variables", "alt"),
        ("e08_var3", "VAR(1), 3 variables", "alt"), ("e09_var12", "VAR(1), 12 variables", "alt"),
        ("e10_allvars", "All 12 variables learn", "alt")]


def evaluation():
    t = [r for r in table(SUM / "eval_relative.csv") if r["sample"] == "full" and r["variable"] == "pinfobs"]
    out = {}
    for sid, label, key in EVAL:
        d = {int(r["h"]): num(r["relative_rmse"]) for r in t if r["variant"] == sid}
        out[sid] = [round(d[h], 3) for h in range(1, 9)]
    items = []
    for h, name in ((1, "One quarter ahead"), (4, "Four quarters ahead"), (8, "Eight quarters ahead")):
        for sid, label, key in EVAL:
            items.append({"group": name, "label": label, "v": [{"key": key, "label": "Relative error", "v": out[sid][h - 1]}]})
    return {"kind": "dots", "unit": "inflation forecast error relative to rational expectations", "x": [0.6, 1.8, 0.2],
            "ref": [{"x": 1, "label": RE, "key": "re"}], "from_ref": 0, "digits": 2, "facet": True, "items": items}


# -------------------------------------------------------------------------------------------- estimations
SWITCH = "Switching"
EST = [("re", RE, "est_ijcb3_re", "i1_re_estimated"), ("alt", "Learners only", "est_ijcb3_learners", "i1_learners_estimated"),
       ("learn", SWITCH, "est_ijcb3_learn", "i1_learn_estimated")]
LEGEND_EST = [{"key": k, "label": lab} for k, lab, _, _ in EST]


def curve(key, label, sid, name, x, what="posterior", style=None, n=101):
    """The density of one parameter on n even points of the axis range x, with its mean and 90% interval."""
    t = [r for r in table(RES / sid / "estimation_densities.csv") if r["name"] == name]
    par = [r for r in table(RES / sid / "estimates.csv") if r["name"] == name]
    if not t or not par:
        raise SystemExit(f"{sid}: no parameter {name}")
    g, v = [num(r["x"]) for r in t], [num(r[what]) for r in t]
    pairs = [(a, b) for a, b in zip(g, v) if b is not None]
    out, k = [], 0
    for i in range(n):
        z = x[0] + i * (x[1] - x[0]) / (n - 1)
        while k + 2 < len(pairs) and pairs[k + 1][0] < z:
            k += 1
        (a, u), (b, w) = pairs[k], pairs[k + 1]
        out.append(max(0.0, u + (w - u) * (z - a) / (b - a)) if a <= z <= b else 0.0)
    cols = ("prior_mean", "prior_q05", "prior_q95") if what == "prior" else ("mean", "q05", "q95")
    m, lo, hi = (num(par[0][c]) for c in cols)
    d = {"key": key, "label": label, "a": x[0], "b": x[1], "v": [float(f"{y:.4g}") for y in out],
         "mean": float(f"{m:.4g}"), "lo": float(f"{lo:.4g}"), "hi": float(f"{hi:.4g}")}
    if what == "prior":
        d["mark"] = "band"
    if style:
        d["style"] = style
    return d


PRIOR = {"key": "ink", "label": "Prior", "mark": "band"}


def densities(rows_, sources):
    """One panel per row (id, title, unit, name in the estimation, axis) with the prior and a curve per source."""
    panels = []
    for pid, title, unit, name, x in rows_:
        have = [s for s in sources if any(r["name"] == name for r in table(RES / s[2] / "estimates.csv"))]
        panels.append({"id": pid, "title": title, "unit": unit, "x": x, "lines":
                       [curve("ink", "Prior", have[0][2], name, x, "prior")] + [curve(k, lab, sid, name, x) for k, lab, sid, *_ in have]})
    return panels


def est_parameters():
    rows_ = [("kappa", "Slope of the Phillips curve", "kappa", "kappa", [0, 0.1, 0.02]),
             ("iota_p", "Price indexation", "iota_p", "iota_p", [0, 0.8, 0.2]),
             ("rho_pi", "Persistence of cost-push shocks", "rho_pi", "rho_pi", [0, 1, 0.2]),
             ("std_eps_pinf", "Size of cost-push shocks", "std_eps_pinf", "std_eps_pinf", [0, 0.6, 0.2]),
             ("tau", "Risk aversion", "tau", "tau", [0, 5, 1]),
             ("phi_pi", "Policy response to inflation", "phi_pi", "phi_pi", [1, 2.5, 0.5])]
    return {"kind": "curves", "columns": 3, "legend": [PRIOR] + LEGEND_EST, "panels": densities(rows_, EST)}


def est_learning():
    rows_ = [("gain", "Gain", "gain.value", "gain.value", [0, 0.1, 0.02]),
             ("memory", "Memory", "switching.memory", "switching.memory", [0, 1, 0.2]),
             ("intensity", "Intensity of choice", "switching.intensity", "switching.intensity", [0, 20, 5])]
    return {"kind": "curves", "columns": 3, "legend": [PRIOR] + LEGEND_EST[1:], "panels": densities(rows_, EST[1:])}


def est_fit():
    """Log likelihood by quarter at the posterior mode, summed up, minus the one with rational expectations."""
    ll = {sid: {r["date"]: num(r["llt"]) for r in table(RES / sid / "estimation_loglik.csv")} for _, _, sid, _ in EST}
    base = ll[EST[0][2]]
    # the file also has the presample, which is no part of the likelihood
    first = (RES / EST[0][2] / "estimation.txt").read_text(encoding="utf-8").split("likelihood from ")[1][:6]
    qs = [q for q in sorted(base, key=q2i) if q2i(q) >= q2i(first)]
    lines = []
    for key, label, sid, _ in EST[1:]:
        if sorted(ll[sid], key=q2i) != sorted(base, key=q2i):
            raise SystemExit(f"{sid}: other quarters than {EST[0][2]}")
        s, cum = 0.0, {}
        for q in qs:
            s += ll[sid][q] - base[q]
            cum[q] = s
        lines.append(line(key, label, cum, qs[0], qs[-1], digits=2))
    return {"kind": "lines", "x": [qs[0], qs[-1]], "columns": 1, "legend": LEGEND_EST[1:], "panels": [
        {"id": "fit", "title": "Cumulative gain in log likelihood over rational expectations", "unit": "log points",
         "y": [-5, 20, 5], "ref": [{"y": 0, "label": RE}], "lines": lines}]}


def est_history():
    a = "1965Q1"

    def get(sid, field):
        return series(RES / sid / "learning.csv", {"variable": "pinf", "field": field})
    share = [line("learn", SWITCH, get("i1_learn_estimated", "n2"), a, END)]
    beta = [line(k, lab, get(run, "beta_pinf"), a, END) for k, lab, _, run in EST[1:]]
    return {"kind": "lines", "x": [a, END], "columns": 1, "mark": {"at": ORIGIN, "label": f"{ORIGIN} origin"}, "legend": LEGEND_EST[1:],
            "panels": [{"id": "beta", "title": "Learners' perceived persistence of inflation", "unit": "AR(1) coefficient",
                        "y": [-0.6, 1.2, 0.3], "ref": [{"y": 1, "label": "Unit root"}], "lines": beta},
                       {"id": "share", "title": "Learners' share of inflation expectations", "unit": "share, end of quarter",
                        "y": [0, 1, 0.25], "ref": [{"y": 0.5, "label": "Equal shares"}], "lines": share}]}


def est_forecast():
    def path(run, var):
        return {r["date"]: None if num(r[var]) is None else 4 * num(r[var]) for r in table(RES / run / "observables.csv")}

    def data(var):                                  # an IRIS databank file: rows of names and comments, then quarters
        t = table(HERE.parent / "models" / "ijcb3" / "data" / "ijcb3_database.csv")
        d = next(iter(t[0]))
        return {r[d]: None if num(r[var]) is None else 4 * num(r[var]) for r in t if r[d][4:5] == "Q"}
    a = "2018Q1"
    panels = []
    for i, var, dvar, title, unit, y in (("inflation", "pinfobs", "pinfobs", "CPI inflation", "%, annualized", [-4, 10, 2]),
                                         ("rate", "robs", "ffr", "Policy rate", "% a year", [0, 10, 2])):
        panels.append({"id": i, "title": title, "unit": unit, "y": y, "lines": [line("data", "Data", data(dvar), a, END)] + [
            line(k, lab, path(run, var), ORIGIN, END) for k, lab, _, run in EST]})
    return {"kind": "lines", "x": [a, END], "shade": FORECAST, "legend": [{"key": "data", "label": "Data"}] + LEGEND_EST, "panels": panels}


# Herbst and Schorfheide (2016), table "Posterior Estimates of DSGE Model Parameters": mean, 5%, 95%
PUBLISHED = [("tau", "Risk aversion", "tau", [0, 5, 1], (2.83, 1.95, 3.82)),
             ("kappa", "Slope of the Phillips curve", "kappa", [0, 1, 0.2], (0.78, 0.51, 0.98)),
             ("psi1", "Policy response to inflation", "psi1", [1, 3, 0.5], (1.80, 1.43, 2.20)),
             ("psi2", "Policy response to the output gap", "psi2", [0, 2, 0.5], (0.63, 0.23, 1.21)),
             ("rA", "Real interest rate, % a year", "rA", [0, 2, 0.5], (0.42, 0.04, 0.95)),
             ("piA", "Inflation target, % a year", "piA", [0, 12, 4], (3.30, 2.78, 3.80)),
             ("gammaQ", "Trend growth, % a quarter", "gammaQ", [0, 1.2, 0.4], (0.52, 0.28, 0.74)),
             ("rho_r", "Interest-rate smoothing", "rho_r", [0.5, 1, 0.1], (0.77, 0.71, 0.82)),
             ("rho_g", "Persistence of spending shocks", "rho_g", [0.85, 1, 0.05], (0.98, 0.96, 1.00)),
             ("rho_z", "Persistence of technology shocks", "rho_z", [0.8, 1, 0.05], (0.88, 0.84, 0.92)),
             ("std_eps_r", "Size of policy shocks", "std_eps_r", [0.1, 0.4, 0.1], (0.22, 0.18, 0.26)),
             ("std_eps_g", "Size of spending shocks", "std_eps_g", [0.4, 1, 0.2], (0.71, 0.61, 0.84)),
             ("std_eps_z", "Size of technology shocks", "std_eps_z", [0.1, 0.4, 0.1], (0.31, 0.26, 0.36))]


def published():
    sid = "est_as07_re"
    panels = []
    for name, title, unit, x, (m, lo, hi) in PUBLISHED:
        panels.append({"id": name, "title": title, "unit": unit, "x": x, "lines": [
            curve("ink", "Prior", sid, name, x, "prior"), curve("re", "Posterior", sid, name, x, style="solid"),
            {"key": "alt", "label": "Published table", "mark": "interval", "mean": m, "lo": lo, "hi": hi}]})
    return {"kind": "curves", "columns": 3, "legend": [PRIOR, {"key": "re", "label": "Posterior", "style": "solid"},
                                                       {"key": "alt", "label": "Published table: mean and 90% interval", "mark": "interval"}],
            "panels": panels}


CHARTS = {"app1": app1, "history": history, "variants": variants, "plm": plm, "replay": replay, "policy": policy,
          "ramsey": ramsey, "losses": losses, "density": density, "inversion": inversion, "decomposition": decomposition,
          "rules": rules, "rules_rmse": rules_rmse, "re_agents": re_agents, "gain": gain, "switching": switching,
          "facility": facility, "evaluation": evaluation, "est_parameters": est_parameters, "est_learning": est_learning,
          "est_fit": est_fit, "est_history": est_history, "est_forecast": est_forecast, "published": published}


def limits(name, chart):
    """Every value of a panel lies inside its axis range; an axis that cuts data is an error."""
    if chart["kind"] == "curves":
        for p in chart["panels"]:
            for d in p["lines"]:                   # a wide prior may be cut off by the axis
                if d["label"] != "Prior" and (d["lo"] < p["x"][0] - 1e-9 or d["hi"] > p["x"][1] + 1e-9):
                    raise SystemExit(f"{name}/{p['id']}: {d['label']}, 90% interval {d['lo']} to {d['hi']} outside the axis")
        return
    for p in chart.get("panels", []):
        v = [x for s in p["lines"] for x in s["v"] if x is not None]
        v += [x for b in p.get("bands", []) for x in b["lo"] + b["hi"]]
        lo, hi = p["y"][0], p["y"][1]
        if min(v) < lo or max(v) > hi:
            raise SystemExit(f"{name}/{p['id']}: values {min(v)} to {max(v)} outside the axis {lo} to {hi}")
    if "items" in chart:
        v = [d["v"] for it in chart["items"] for d in it["v"]]
        if min(v) < chart["x"][0] or max(v) > chart["x"][1]:
            raise SystemExit(f"{name}: values {min(v)} to {max(v)} outside the axis {chart['x'][:2]}")


def main():
    check = "--check" in sys.argv[1:]
    OUT.mkdir(parents=True, exist_ok=True)
    stale = []
    for name, make in CHARTS.items():
        chart = make()
        limits(name, chart)
        text = json.dumps(chart, ensure_ascii=False, separators=(",", ":")) + "\n"
        f = OUT / f"{name}.json"
        if check:
            if not f.exists() or f.read_text(encoding="utf-8") != text:
                stale.append(name)
            continue
        f.write_text(text, encoding="utf-8", newline="\n")
        print(f"{name:14s} {len(text) / 1024:6.1f} kB")
    if check:
        print("out of date: " + ", ".join(stale) if stale else "all charts match the results")
        return 1 if stale else 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
