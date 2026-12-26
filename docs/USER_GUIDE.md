# HetLearn user guide

HetLearn is a MATLAB toolbox on IRIS 20230622 (MATLAB R2025a) for forecasts and scenarios with
two kinds of agents: rational-expectations (RE) agents and adaptive learners, who forecast with a
perceived law of motion (PLM) updated by recursive least squares (RLS) and whose population shares
switch on past forecast errors, after Özden (2025, International Journal of Central Banking (IJCB)
21(1)). It also estimates the parameters of such models. This guide covers the project's model
packages and scenario tree, where each assumption lives, the checks every option is subject to, the
outputs, the project runner and the estimation (section 8).

This version describes the toolbox as of 24 December 2026.

The website, <https://hetlearn.github.io/iris_toolbox_learning/> (source in `docs_site/`), is the
introduction: installation, quick start, the Application 1 tutorial, the applications, one page
per option group, the option table and the function list. This guide is the reference behind it
and does not repeat those pages. The equations, timing conventions and algorithms are in the
technical appendix, `docs/technical_appendix/`; the design specification (generator, engine
stages, file contracts, tests and their tolerances) is `docs/DESIGN.md`. Section numbers such as
"DESIGN 19" refer to it. All paths are relative to the project root, the folder that holds
`setup_paths.m` (`<project root>` in commands).

---

## 1. What is what

### 1.1 Project map

The README gives the short layout; this table adds who writes each file.

| Path | What it is | Edited |
|---|---|---|
| `setup_paths.m` | Starts IRIS (the folder in the environment variable `HETLEARN_IRIS_DIR`, else `IRIS-Toolbox-Release-20230622` next to the project root), then adds `toolbox/`, the IRIS patch, `config/` and `scenarios/` with every subfolder to the path | Not edited; set `HETLEARN_IRIS_DIR` if IRIS is elsewhere |
| `config/master_options.m` | Project-wide option values: the project baseline (the `o.*` lines; 1.4) and commented knobs below them | By hand |
| `scenarios/sw07/<folder>/<id>.m` | The scenario files (72) of the Smets and Wouters (2007; SW07) package, one function per file. Each calls its parent and sets what differs | By hand |
| `scenarios/ijcb3/app1_peak/`, `scenarios/as07/app1_peak/` | Application 1 on the two template packages: `i1_re`, `i1_learn`, `a1as_re`, `a1as_learn` (3.6) | By hand |
| `scenarios/ijcb3/estimation/`, `scenarios/as07/estimation/` | The estimations `est_*` and the forecasts at the estimates `i1_*_estimated` (8.7) | By hand |
| `scenarios/sw07/INDEX.csv` | One row per SW07 scenario file: folder, id, parent, options it sets, compare_with, has_results, title | Written by `python scenarios/build_index.py` |
| `models/sw07/`, `models/ijcb3/`, `models/as07/` | Model packages: model file, parameters, data, `model_spec.m`, validation (1.2); ijcb3 and as07 are templates. `models/<name>/estimates/` holds copies of estimates (8.6) | By hand, when the model, its parameters or its data change |
| `run_applications.m` | Runner for the SW07 applications, model variants and forecast evaluation: run groups, run log, evaluation parts and merge | By hand, to change a group, the decompositions or the evaluation settings |
| `run_br_app1.m`, `run_br_portfolio.m` | Runners of the thirteen further expectation rules (section 7): Application 1, then impulse responses and the Kalman one-step errors; both write `results/br_portfolio/` | By hand |
| `results/<id>/` | Output of one scenario run (5.1) | Written by each run (overwritten) |
| `results/run_log.csv` | One row per run, decomposition and evaluation part | Appended by `run_applications` |
| `results/eval_sw07_v3/` | The project's forecast evaluation: parts and merged tables (5.3) | Written by `run_applications('eval')` |
| `results/summary_v3/build_summary_v3.m` | Summary tables and checks of the SW07 runs | By hand |
| `toolbox/+hetlearn/` | The toolbox | Not edited for a scenario or model change |
| `toolbox/iris_patches/+model/Insertable.m` | Shadow copy of one IRIS file so that IRIS 20230622 optimal policy runs on R2025a; the IRIS installation is untouched | Not edited |
| `models/<name>/generated/` | Extended model files and RE filter caches (6.2) | Written by the toolbox; delete a file to force a rebuild |
| `tests/` | `run_tests.m` (30 suites), the toy New Keynesian (NK) package `tests/toy_nk/`, test scenarios `tests/scenarios/tsw07_*.m` and the test master options `tests/scenarios/master_options.m` (6.3), references `tests/reference/`, the test models of `test_re_info` in `tests/models/` (a hand-written SW07 model in which RE agents use t-1 information, the RE(t-1) model; a Dynare cross-check, a closed-form Phillips curve) and the models of the published examples for the further expectation rules (an asset market, a three-equation New Keynesian model, forward guidance, a three-equation economy with an inflation or a price-level target) | Only when the toolbox changes |
| `tests/output/` | Test runs | Disposable |
| `docs/` | This guide, `DESIGN.md`, `technical_appendix/` | By hand |
| `docs_site/`, `mkdocs.yml`, `.github/workflows/docs.yml` | The website: its MkDocs sources, the configuration, and the workflow that builds and publishes it on every push to `main` that touches the site | By hand |
| `LICENSE` | MIT license | |

Model packages, scenario files and the master options are written by hand; the toolbox writes
`results/` and `generated/`. No scenario or model change needs a toolbox edit.

### 1.2 The three model packages

| Package | Model | Parameters | Observables, filter range | Forward-looking variables | `spec.policy` |
|---|---|---|---|---|---|
| `models/sw07/` | Smets and Wouters (2007) | Two sets: the published SW07 posterior mode for 1966Q1-2004Q4 (`sw07_params_original.m`, selected by the project baseline through `model_params`), and swX1, a Dynare re-estimate on 1966Q1-2026Q2 (`sw07_params.m` = `spec.params`, the toolbox default) | `dy`, `dc`, `dinve`, `dw`, `labobs`, `pinfobs`, `robs`; 1965Q1-2026Q2; every observable NaN in the COVID-19 quarters 2020Q1-2020Q3 | 12: `invef`, `rkf`, `pkf`, `cf`, `labf`, `inve`, `pinf`, `rk`, `pk`, `c`, `lab`, `w` | yes: Taylor rule by label; loss targets `pinf`, `ygap`, `r`, `dr` |
| `models/ijcb3/` | Three-equation NK model of IJCB (sec. 2.1) | IJCB Table 1, posterior means of the heterogeneous-expectations model (`ijcb3_params.m`) | `yobs`, `pinfobs`, `robs`; 1960Q1-2026Q2; `robs` NaN in the 36 quarters at the effective lower bound (ELB) | `y`, `pinf` | no |
| `models/as07/` | An and Schorfheide (2007) | Herbst and Schorfheide (2016) published posterior means; measurement errors fixed as in the book's code (`as07_params.m`) | `dy`, `pinfobs`, `robs`; 1965Q1-2026Q2; `robs` NaN in the 36 ELB quarters | `y`, `pinf` | no |

Every scenario in this guide runs on `models/sw07/`; ijcb3 and as07 are kept as templates for new
packages (3.6).

Each package has a `README.md` (model, parameters, units, open issues), `data/README.md` and
`data/build_database.m` (how the database is built and refreshed), and `validation/` (checks
against Dynare or the authors' code). Scenarios use the parameter sets in the table, except the
forecasts at the estimates (8.7); `hetlearn.estimate` estimates parameters of any package
(section 8). swX1 was estimated with Dynare 4.6.1 outside this repository;
`models/sw07/estimation/` holds copies of that run (`swX1.mod`, the mode, the log, a comparison
with the published mode) for provenance, and nothing re-runs them.

SW07 data note. `models/sw07/data/build_database.m` sets all seven observables to NaN in
2020Q1-2020Q3 (`covid_nan_quarters`; `[]` keeps those quarters). The RE filter treats them as
missing and its fit check skips them. Downstream, the learners keep learning on the smoothed
values there (on the filtered values under `history.re_states = 'filtered'`, 4.7),
`hetlearn.evaluate` drops the targets in those quarters, and the inversion history
(`history.mode = 'inversion'`) has nothing to exogenize there, so it differs from the RE smoother
from 2020 on. swX1 was estimated with those quarters in the data.

### 1.3 How a run moves through the code

`hetlearn.run(cfg)` does, in order:

1. `hetlearn.load_options`: merges `hetlearn.defaults()` < `config/master_options.m` < `cfg`,
   checks every name and value (section 4).
2. `hetlearn.load_spec(cfg.model)`: reads `models/<name>/model_spec.m`.
3. `hetlearn.load_model`: writes (if needed) the extended model
   `generated/<name>_ext_<tag>.model` with `hetlearn.extend_model` (collapse test included),
   computes the anchored-RE coefficients (`hetlearn.re_anchor_coefficients`), loads and solves.
4. `hetlearn.re_filter`: RE Kalman filter and smoother (smoothed and filtered databanks),
   cached in `generated/refilter_*.mat`.
5. `hetlearn.engine.core`: initial state (`state_init`), history stage (`history`: learning on
   the RE-smoothed history, the inversion or the Kalman history), shocks (`build_shocks`),
   conditions (`conditions_prepare`), forecast quarter by quarter (`forecast`: `step`, then
   `update_learning`, which calls the projection facility `facility`), result (`assemble`).
6. `hetlearn.density.run`, when `density.enabled`.
7. `hetlearn.engine.save_results`: writes `results/<id>/`.

| Toolbox folder | Contents |
|---|---|
| `toolbox/+hetlearn/` | Public functions (listed on the website's Functions and outputs page) |
| `+engine/` | `core`, `history` (with `history_db`, the databank of the history loop), `forecast`, `step`, `update_learning`, `ntypes`, `facility`, `shares_for_mode`, `state_init`, `start_beliefs`, `levels`, `build_shocks`, `conditions_prepare`, `conditions_key`, `backward_simulate`, `solve_model`, `fast_solver`, `record`, `assemble`, `save_results`, `load_result`, `kalman_history` |
| `+plm/` | PLM system (`build_system`), PLM blocks for the facility (`blocks`), companion matrix, the learners' forecast expressions and values, anchored-RE parameter names, rule terms |
| `+rls/` | One step of learning: `update` (RLS, IJCB eq. 13), `sac` (sample autocorrelation), `kf` (Kalman filter), `social` (social learning) (4.3) |
| `+gain/` | Gain rules `constant`, `koz` (the endogenous gain) and `decreasing` (4.4); `gain.rule` names the function |
| `+switching/` | `discrete_choice` (IJCB eqs. 14-15), `init_fitness` and their N-type versions, `bayes` (7.2); `switching.rule` names the function |
| `+init/` | Initial beliefs (`beliefs.init.method`): `re_moments`, `equilibrium`, `training_ols` (also for `'presample'`), `user`; `joint_moments` for the Kalman filter |
| `+policy/` | Ramsey setup, policy loss, `loss.csv` |
| `+density/` | Draws, the RE fast path, quantiles, density outputs |
| `+estimation/` | Priors, bounds, likelihood and posterior, the search for the mode, the Hessian, the chains, the marginal likelihood (section 8; DESIGN 20) |
| `+util/` | Dates, MD5 hashes, the reader of a loaded model, the writer of comma-separated values (CSV) files |

### 1.4 The project baseline

`config/master_options.m` sets it, so every SW07 scenario inherits it. `hetlearn.defaults()` holds
the toolbox defaults, which the tests use (6.3).

| Option | Project baseline | Toolbox default |
|---|---|---|
| `model_params` | `'sw07_params_original'`: published SW07 mode, 1966Q1-2004Q4 | `''` = `spec.params` (`sw07_params`, swX1, 1966Q1-2026Q2) |
| `gain.rule`, `gain.value` | `'koz'`, the endogenous gain (4.4), start gain 0.05 (the other `gain.koz.*` at their defaults) | `'constant'`, 0.0585 |
| `switching.intensity`, `switching.memory` | 2, 0.8 | 0.51, 0.6 |
| `beliefs.plm.default`, `beliefs.info`, `shares.init_n2` | `'ar1'`, `'lagged'`, 0.5 | the same |
| `expectations.re_info` | `'lagged'`: RE agents use E_{t-1} x_{t+1} for the learning set | `'current'` |
| `expectations.re_variant` | `'anchored'` | the same |
| `history.re_states` | `'filtered'`: the RE forecasts, the learners' data and the realized values in the fitness errors come from the one-sided filter | `'smoothed'` |
| `projection.facility` | `'alm'`: an actual law of motion (ALM) without a stable solution reverts the beliefs, then keeps last quarter's model shares (4.6) | `'plm_alm'` |

Where the project baseline does not apply:

- **Application 4** (`a4_rule_re.m` and `a4_rule_learn.m`, the `cfg.expectations.re_info` line,
  inherited by the other twelve app-4 files): `'current'`, because Ramsey policy is not supported
  with `'lagged'` (`hetlearn:options:unsupported`). This is the only deviation among the
  applications.
- **The inversion and the Kalman history** (`a6_inv_learn.m`, `a6_kalman_re.m`,
  `a6_kalman_learn.m`, the `cfg.history.re_states` line): `'smoothed'`, because `'filtered'` is
  an error with `history.mode = 'inversion'` or `'kalman'`; those histories are one-sided
  already.
- **Variants that change one baseline setting on purpose:** `v3_all_plm_alm` (facility
  `'plm_alm'`), `v4_const` (a constant gain of 0.05), `v4_decreasing` (the decreasing gain), the four
  `v5_*` files (intensity of choice 0.5 or 2.25, memory 0.75 or 0.95) and `br26_experience` (a constant gain of
  0.018). `br17_heuristics` has its own switching, and `br27_model_averaging` sets the facility
  `'plm_alm'` (7.7).
- **The templates** (`i1_re.m`, `a1as_re.m`) pin their own settings and set `model_params = ''`,
  so the project baseline does not reach them.
- **The tests** read `tests/scenarios/master_options.m` (the toolbox defaults), not this file.

Under `expectations.re_info = 'lagged'` the RE benchmark of an application is the RE model with
t-1 information for inflation, the RE(t-1) model, not `models/sw07/sw07.model` (4.2).

To run a scenario on the toolbox defaults, set in it `model_params = ''`,
`gain.rule = 'constant'`, `gain.value = 0.0585`, `switching.intensity = 0.51`,
`switching.memory = 0.6`, `expectations.re_info = 'current'`, `history.re_states = 'smoothed'`
and `projection.facility = 'plm_alm'`.

**`model_params`** names a parameter function in the model package folder, used in place of
`spec.params` for that run: by `hetlearn.load_model`, and through it by the generator checks, the
anchored-RE coefficients, the policy discount and the RE filter, whose cache key hashes the
parameter values, so each set has its own caches. A name that is not a file of the package stops
the run (`hetlearn:load_model:params`). Example: `cfg.model_params = '';` runs a scenario on swX1.

---

## 2. Quick start

Installation, a first run and the Application 1 tutorial are on the website (Installation, Quick
start, Application 1). From MATLAB, in short:

```matlab
cd('<project root>')
setup_paths                                   % once per MATLAB session
run_applications('app1')                      % a1_re, a1_learn; two rows in results/run_log.csv
T = hetlearn.compare({'a1_re', 'a1_learn'}, {'pinfobs', 'robs'})   % levels and differences
```

`res = hetlearn.run(a1_learn());` runs one scenario without the runner (same results folder, no
row in the run log). A fresh clone has no `results/`; `run_applications('all')` runs every SW07
group (app1-app6, var1-var5, eval), about three hours on one laptop, most of it the evaluation
(6.1 runs it faster in parallel sessions).

---

## 3. Change an assumption

### 3.1 How a scenario gets its options

- **Precedence:** `hetlearn.defaults()` < `config/master_options.m` < the scenario's `cfg`,
  merged field by field; the checks are in section 4.
- **Inheritance is a function call.** A scenario file is a function that returns a partial option
  tree. It starts with its parent, `cfg = a1_learn();`, and sets only what differs. Some files
  copy one block from a sibling, e.g. `a3_loose_learn.m`: `c = a3_loose_re(); ...
  cfg.conditions = c.conditions;`.
- **Each result records its options:** `res.cfg` in `results/<id>/results.mat`.
- **Saved results never update themselves.** After an edit, rerun the scenario and everything
  below it in the tree (3.2); `run_applications` reruns whole groups in dependency order. A
  scenario named in `compare_with`, or used as a `'delta'` reference, is run first only when it
  has no results at all; after an edit it needs an explicit rerun.

### 3.2 The scenario tree

Indentation means "inherits from". "(block from X)" means the file copies one option block from
file X.

```
sw07_re                          base: every option listed, commented at the value it inherits
    e01_re
    a1_re                        RE parent of the applications
        a2_re
        a3_loose_re
            a3_tight_re
        a4_rule_re
            a4_ramsey_balanced_re
                a4_ramsey_balanced_re_mc     re_variant 'model_consistent': the RE Ramsey benchmark
                a4_ramsey_hawk_re
                    a4_ramsey_hawk_re_mc
                a4_ramsey_dove_re
                    a4_ramsey_dove_re_mc
                a4_ramsey_smooth_re
                    a4_ramsey_smooth_re_mc
        a5_markup_re
            a5_demand_re
        a6_smooth_re
            a6_kalman_re         history.mode 'kalman': RE(t-1) benchmark of the Kalman history
    sw07_learn                   mode 'switching' (learning on inflation)
        e02_learn
            e04_learn_all_learners
        a1_learn                 learning parent of the applications, variants and further rules
            a2_learn
            a3_loose_learn       (block from a3_loose_re: conditions)
                a3_tight_learn
            a4_rule_learn
                a4_ramsey_<w>_learn   (block from a4_ramsey_<w>_re: policy), w = balanced, hawk, dove, smooth
            a5_markup_learn      (block from a5_markup_re: density)
            a5_demand_learn      (block from a5_demand_re: density)
            a6_smooth_learn
                a6_inv_learn
                a6_kalman_learn  history.mode 'kalman'
            v1_mc_learn
                e03_learn_mc
            v2_ar2
                e05_ar2
            v2_ar1nc
                e06_ar1nc
            v2_reg
                e07_reg
            v2_var3
                e08_var3
            v2_var12
                e09_var12
            v3_all               learning on all 12 variables, facility 'alm' as in the project baseline
                v3_all_plm_alm, v3_all_alm, e10_allvars
            v4_const             constant gain 0.05 (the project baseline gain is endogenous)
                v4_const_full
            v4_decreasing        decreasing gain 1/t
            v5_chi050, v5_chi225, v5_omega075, v5_omega095   intensity of choice or memory changed alone
            br01_level_k, br05b_cd_learn, br07_myopia_anchoring, br10_diagnostic, br17_heuristics,
            br19_target_believers, br20_sample_autocorrelation, br23_intercept_only, br24_mean_only,
            br25_kalman_filter, br26_experience, br27_model_averaging, br28_social_learning
                                 further rules (section 7)
i1_re                            ijcb3 template (starts from struct(), not from sw07_re)
    i1_learn
    est_ijcb3_re                 estimation, rational expectations (section 8)
        i1_re_estimated          forecast at the estimates
        est_ijcb3_learn          estimation, switching (blocks from i1_learn: expectations, gain, switching)
            i1_learn_estimated
            est_ijcb3_learners   estimation, learners only
                i1_learners_estimated
a1as_re                          as07 template
    a1as_learn
est_as07_re                      estimation, a published posterior reproduced (section 8)
```

An edit to `a1_learn.m` therefore reaches every learning application and variant, the thirteen
further rules, and the evaluation variants e03 and e05-e10 through their parents. The evaluation
still overrides origin, horizon, shocks, conditions, density and comparisons (5.3).

The groups of `run_applications` (function `group_table`) are app1-app6, var1-var5 and eval. The
app6 group does not run the Kalman pair: `hetlearn.run(a6_kalman_re())` and
`hetlearn.run(a6_kalman_learn())` run it. No group holds the `br*` files; `run_br_app1('run')`
runs them with `a1_re` and `a1_learn` (section 7).

### 3.3 Where each assumption lives

Files are in `scenarios/sw07/` unless a path is given. Each entry names the line or block to edit.

| Assumption | Where | Reaches | Rerun |
|---|---|---|---|
| The project baseline: parameter set, gain rule and start gain, intensity of choice, memory, initial share, PLM, information sets, RE states, facility | `config/master_options.m`, the `o.*` lines (1.4) | every SW07 scenario; not the templates | all groups |
| Forecast origin, horizon | `base/sw07_re.m`, the block under "forecast origin and horizon": `hetlearn.find_peak` over 2020Q1-2024Q4, the assert on 2022Q2, `cfg.forecast.horizon = 16` | every SW07 file except the `a6_*` files and `v4_const_full` (their own `cfg.forecast.*` lines) and the evaluation (set by the runner) | app1-app5, var1-var5, `run_br_app1('run')` |
| Expectations mode | the `cfg.expectations.mode` line of `base/sw07_re.m` (`'rational'`), `base/sw07_learn.m` (`'switching'`), `eval/e04_learn_all_learners.m` (`'learning'`) | children | per file |
| Variables that learn | the `cfg.expectations.variables` line of `base/sw07_re.m` (`{'pinf'}`) and `var3_allvars/v3_all.m` (`'all'`) | children | var3 |
| RE variant | toolbox default `'anchored'`; `var1_re_variant/v1_mc_learn.m` and `app4_ramsey/a4_ramsey_<w>_re_mc.m` set `'model_consistent'` | children | var1, app4 |
| Projection facility | project baseline `'alm'`; `var3_allvars/v3_all_plm_alm.m` sets `'plm_alm'`, `v3_all_alm.m` `'alm'`; `br_portfolio/br27_model_averaging.m` sets `'plm_alm'` | | var3; `run_br_app1('run')` |
| RE information set, RE states of the history | project baseline `'lagged'`, `'filtered'`; `app4_ramsey/a4_rule_re.m` and `a4_rule_learn.m` set `re_info = 'current'`; `app6_history/a6_inv_learn.m` and the `a6_kalman_*` files set `re_states = 'smoothed'` | children | app4, app6 |
| PLM | the `cfg.beliefs.plm.*` lines of `var2_plm/v2_ar2.m`, `v2_ar1nc.m`, `v2_reg.m`, `v2_var3.m`, `v2_var12.m` and of `br_portfolio/br24_mean_only.m`, `br25_kalman_filter.m` | the matching `e05`-`e09` | var2, eval; `run_br_app1('run')` |
| Information timing of the learners | `beliefs.info = 'lagged'` (project baseline and toolbox default) | | |
| Gain | project baseline: the endogenous gain from 0.05; `var4_gain/v4_const.m` (`gain.rule = 'constant'`, 0.05) and `br_portfolio/br26_experience.m` (0.018) set a constant gain; `var4_gain/v4_decreasing.m` the decreasing gain | `v4_const_full` | var4 |
| Intensity of choice, memory | project baseline 2 and 0.8; the `cfg.switching.*` line of `var5_switching/v5_chi050.m`, `v5_chi225.m`, `v5_omega075.m`, `v5_omega095.m` and of `br_portfolio/br17_heuristics.m` | | var5; `run_br_app1('run')` |
| Policy deviation: size, dates | the `cfg.conditions` struct of `app3_policy/a3_loose_re.m`; sign: `cfg.conditions.values = 0.25` in `a3_tight_re.m` and `a3_tight_learn.m` | all four app3 files | app3 |
| Ramsey loss weights | the `cfg.policy.loss` line of `app4_ramsey/a4_ramsey_balanced_re.m` and of the hawk, dove and smooth files; the summary builder repeats them (`W` in `build_summary_v3.m`) | the matching `_re_mc` and `_learn` files | app4 |
| Loss horizon (80 quarters) | the `cfg.policy.loss_horizon` line of `app4_ramsey/a4_rule_re.m` and `a4_rule_learn.m` | every app4 file | app4 |
| Density: shocks, draws, sigma, seed | the `cfg.density.*` lines of `app5_density/a5_markup_re.m`; `a5_demand_re.m` changes `cfg.density.shocks` | the matching `_learn` file (copies the block) | app5 |
| Shock replay | `cfg.shocks.source = 'smoothed'` in `app2_replay/a2_re.m` and `a2_learn.m` | | app2 |
| History backed out with the learning model | `cfg.history.mode = 'inversion'` in `app6_history/a6_inv_learn.m`; `'kalman'` in the `a6_kalman_*` files | | app6; the Kalman pair directly |
| Decomposition: groups, scenarios, range, variables | `run_applications.m`, function `decompose_app6` (`groups`, `ids`, `rng` and the variables of the `hetlearn.decompose` call) | | `run_applications('decompose')` |
| Evaluation: variants, benchmark, origins, horizon, parts, subsamples | `run_applications.m`, function `eval_settings` (`E.variants`, `E.benchmark`, `E.origins`, `E.horizon`, `E.nparts`, `E.subsamples`) | | eval |
| Run groups | `run_applications.m`, function `group_table` | | |
| Further expectation rules | `br_portfolio/br*.m` (7.7) | | `run_br_app1('run')` |
| Model parameters, data | `models/<name>/<name>_params.m` (`spec.params`), or another parameter file of the package named by `model_params` (project baseline: `sw07_params_original.m`); `models/<name>/data/build_database.m` | every scenario of that model | all; the RE filter cache key includes both, so the next run filters again |

Every SW07 file calls `sw07_re`, so an assert that fails there stops every SW07 run, the
evaluation included. A fixed origin replaces the `find_peak` block by
`cfg.forecast.origin = qq(2023, 4);`. Conditions must lie inside the horizon (app 3 uses
2022Q3-2023Q2).

### 3.4 Two worked examples

The website's option pages show each option with working code. Two patterns are not there.

A sweep over the intensity of choice without new files:

```matlab
for chi = [0.25 0.51 1]
    cfg = a1_learn();
    cfg.id = sprintf('sweep_chi%03d', round(100*chi));   % results/sweep_chi025/ ...
    cfg.switching.intensity = chi;
    hetlearn.run(cfg);
end
T = hetlearn.compare({'a1_re', 'sweep_chi025', 'sweep_chi100'}, {'pinfobs'});
```

A separate forecast evaluation by hand, outside the runner:

```matlab
E = hetlearn.evaluate('my_eval', {'e01_re', 'e02_learn'}, [qq(2010,1), qq(2024,2)], ...
    struct('horizon', 8, 'subsamples', struct('post2008', [qq(2008,1), qq(2019,4)])));
```

It writes `results/eval_my_eval/`. `hetlearn.evaluate_tables` rebuilds the tables from a saved
`errors_long.csv` without rerunning any forecast.

### 3.5 Add a scenario

1. **Write the file.** Copy the closest file, rename the function and the file, set `cfg.id` to
   the file name and change what differs. Ids are function names: `compare_with`, `'delta'`
   references and `run_applications` find scenarios by name, so names must be unique on the
   path. Any folder under `scenarios/` is on the path (`setup_paths` adds every subfolder; run
   it again after a new folder is created in an open session).
2. **Run it:** `run_applications('my_id')` (logged under its group, or under `single` while it
   is in none) or `res = hetlearn.run(my_id());`.
3. **Put it in a group:** function `group_table` in `run_applications.m`. Add the id to a group's
   list after its parents and comparison targets, or add a row such as
   `'app7', {'a7_re', 'a7_learn'}`. A new row is part of `'all'` automatically.
4. **Index:** `python scenarios/build_index.py` rewrites `scenarios/sw07/INDEX.csv` (it covers
   `scenarios/sw07/` only).

### 3.6 Add a model package

The website's page on a new model (`docs_site/adding-a-model.md`) takes a model file to a first
run: the package contract `model_spec.m`, the generated toggles, the collapse test, the first
scenarios and the limits. The two template packages show what SW07 does not:

- **Missing data:** ijcb3's `robs` is NaN in the ELB quarters; the filter skips the NaN and
  infers a shadow rate from the rule (`models/ijcb3/README.md`, "ELB treatment").
- **Measurement errors:** as07 declares them as IRIS measurement shocks (`std_me_dy`,
  `std_me_pinfobs`, `std_me_robs` in `as07_params.m`; 0 removes them).
- **Units:** as07's model `pinf` is in percent per quarter while its observables `pinfobs` and
  `robs` are annualized, hence `report.scale` 1 for them. chi = 0.51 applies because the
  learners forecast the model variable in percent per quarter.
- **No `spec.policy`:** `policy.mode = 'ramsey'` is an error for these packages and no loss is
  computed.
- **Validation:** `models/ijcb3/validation/check_model.m` and `models/as07/validation/check_model.m`
  check each package against the original model or the authors' code (results in
  `validation/RESULTS.txt`).

ijcb3 is the smallest package (as07 was built from it), so a new package starts as a copy of
`models/ijcb3/`. New scenarios start from `cfg = struct();` as `i1_re.m` does, not from
`sw07_re`, which loads SW07 and asserts the SW07 peak. A new package needs its own report
section.

---

## 4. Option checks and errors

The option table, with every option's default, values, project baseline and website page, is
the website's Options reference (`docs_site/reference/options.md`);
`scenarios/sw07/base/sw07_re.m` lists each option as a commented line at the value a scenario inherits. This
section gives what the table leaves out: the checks `hetlearn.load_options` and the loader apply,
the meanings that need more than a table cell, and every option error. Function signatures are on
the website's Functions and outputs page and in `help hetlearn.<name>`.

### 4.1 Identification and forecast

- `id`: the results folder name; use the scenario function name.
- `model`: a folder under `models/`, or a folder path.
- `model_params`: see 1.4. A name that is not a file of the package stops the run
  (`hetlearn:load_model:params`).
- `param_values`: a struct with values that replace those of the parameter function, e.g.
  `struct('kappa', 0.05)`; it can hold any parameter of the model file and `std_<shock>`. A child
  scenario's fields are added to its parent's. `hetlearn.at_estimates` fills it (8.6). A name that
  is not a parameter stops the run (`hetlearn:load_model:params`).
- `estimation`: read by `hetlearn.estimate` only (8.1).
- `forecast.origin` is required: the last quarter of data used; the forecast starts the quarter
  after. `forecast.horizon` is a positive integer.
- `compare_with`: writes `compare_<id>.csv` (this run minus that one, observables, horizon); a
  target without results is run first.
- `report.variables`: reserved; converted to a cellstr and read by no code.

### 4.2 Expectations

- `expectations.mode`: `'rational'` sets the learners' share to 0, `'learning'` to 1,
  `'fixed_shares'` to `shares.fixed_n2`, and `'switching'` lets it switch on forecast
  performance. In mode `'rational'` the learning variables keep their blocks with RE share 1:
  the run is exactly RE, and beliefs and shares are tracked as diagnostics.
- `expectations.variables`: the forward-looking variables whose expectations mix RE agents and
  learners; the rest stay RE. `'all'` is every forward-looking variable (SW07: 12). A name that
  is not forward-looking stops the load (`hetlearn:load_model:notForward`);
  `[m, info] = hetlearn.load_model(spec, opts)` lists the candidates in
  `info.meta.forward_vars`. With anchored RE and every forward-looking variable learning, the
  model has no leads; 4.6 says how the facility treats that case.
- `expectations.re_variant`: `'anchored'` (IJCB sec. 2.3.1): RE agents use the pure-RE model's
  forecast at the current state, which `hetlearn.re_anchor_coefficients` computes.
  `'model_consistent'`: RE agents forecast the heterogeneous economy, which is re-solved every
  quarter with the current beliefs and shares. Under the Taylor rule the two give the same RE
  path; under Ramsey policy they do not (6.4).
- `expectations.re_info`: `'lagged'` replaces E_t x_{t+1} by E_{t-1} x_{t+1} for the learning
  variables; other variables keep E_t. With `beliefs.info = 'lagged'` both types then forecast
  x_{t+1} with data up to t-1, and both fitness errors are two-step errors. Everything RE in the
  scenario follows: the RE benchmark (mode `'rational'`) is the RE(t-1) model, the anchored RE
  agents forecast with it, and the RE history (filter, smoother, RE forecasts, RE-moment initial
  beliefs) uses it. A lagged learning run therefore compares with a lagged RE run. The loader
  uses its own generated file, `<name>_ext_<tag>_relag.model` (DESIGN 19). Checks: learning
  variables need a maximum lead of 1 (`hetlearn:load_model:reInfo`); the learning set must not
  be empty, so `hetlearn.load_options(struct())` under the project master is an error (every
  SW07 scenario gets `{'pinf'}` from `sw07_re.m`); Ramsey policy is not supported
  (`hetlearn:options:unsupported`).
- `beliefs.info`: `'lagged'`: learners see data up to t-1; the forecast of a first-order autoregressive (AR(1)) PLM is
  `alpha + beta*(alpha + beta*x{-1})`. `'current'`: period-t data as in IJCB eq. 12; forecast
  `alpha + beta*x`. The extended model holds both forms behind the toggle `br_info_current`. The
  belief updates are the same under both; the forecasts, and so the shares, differ.
- `expectations.types` and `expectations.transforms`: section 7.

### 4.3 Beliefs and perceived laws of motion

- `beliefs.update`: how the coefficients of the PLMs move. `'rls'`, `'sac'` (sample
  autocorrelation learning), `'kf'` (a Kalman filter, `beliefs.kf`), `'social'` (social learning,
  `beliefs.social`), all three described below, or `'fixed'` (held at the initial values).
- `beliefs.plm.default`: the PLM of every learning variable without an entry of its own;
  `'var1'` is one vector autoregression of order 1 (VAR(1)) over the learning set and cannot be
  combined with `beliefs.plm.var.variables`.
- `beliefs.plm.by_var.<x>`: a shorthand such as `'ar2'`, or `.regressors` (a cellstr of lagged
  variables, lag 1 or more, e.g. `{'pinf{-1}', 'ygap{-1}', 'r{-1}'}`) and `.constant` (`true`).
  An entry for a variable that does not learn sets its auxiliary PLM. VAR members take no
  `by_var` entry.
- `beliefs.plm.derived.<name>`: a regressor defined as a linear expression in model variables,
  e.g. `'y - yf'`; it becomes a model variable. The expression may use declared names, numbers,
  `+ - * /` and parentheses only.
- `beliefs.plm.var`: a VAR PLM over a cellstr of variables or `'learning'`.
- Regressors that do not learn get an auxiliary AR(1) PLM, learned the same way; VAR members
  that do not learn are auxiliary VAR equations.
- `beliefs.init.method`: `'re_moments'` (the RE model's moments, IJCB sec. 3.1),
  `'equilibrium'` (beliefs that reproduce themselves at the initial shares, phi = T(phi), with T
  the regression coefficients at the moments of the economy that phi creates; Hommes and Zhu 2014;
  `hetlearn:init:equilibrium` if none is found), `'presample'` (OLS on the filtered values of the
  quarters before `beliefs.init.date`; with `history.mode = 'kalman'` and in estimations),
  `'training_ols'` (ordinary least squares (OLS) over `beliefs.init.training_range` on the RE
  history the learners watch, `history.re_states`; the range is required), or `'user'`
  (`beliefs.init.values.<x>` with `.alpha`, `.beta` or `.phi`, optional `.R`; anything missing
  comes from the RE moments, and another field is an error).
- `beliefs.init.date`: `[]` = the first filter date + 4 quarters (SW07: 1966Q1).

**PLM consistency check (`hetlearn:load_model:plmMismatch`).** The generated model file gives
every forward-looking variable the default PLM as its own equation; a run gives a forward-looking
variable outside the learning set, used as a regressor in a learning variable's PLM, an auxiliary
AR(1). With `beliefs.plm.default = 'ar1'` the two agree. With a non-AR(1) default (`'ar2'`,
`'ar1_noconst'`, `'var1'`) and such a regressor they differ, and `hetlearn.load_model` stops.
The fix is to set `beliefs.plm.by_var.<u>` for that regressor `u`, so that the generated file and
the run use the same PLM for it. The same error is raised when a PLM parameter is not declared in
the generated file.

**Sample autocorrelation learning (`beliefs.update = 'sac'`).** The learners forecast with
`x_t = a + b*(x_{t-1} - a)`, where a is the sample mean and b the first-order sample
autocorrelation (Hommes and Zhu 2014). The gain g_t is the one of 4.4. After quarter t:

    e_t = x_t - a_{t-1},   u_t = x_{t-1} - a_{t-1}
    a_t = a_{t-1} + g_t*e_t
    v_t = v_{t-1} + g_t*(e_t^2 - v_{t-1})
    b_t = b_{t-1} + g_t*(e_t*u_t - b_{t-1}*e_t^2)/v_t

- Under least squares the constant and the slope are free. Here the constant is a*(1 - b), and b is
  an autocorrelation. Once the initial beliefs have lost their weight, `abs(b)` is at most
  sqrt(1 - g) with a constant gain and below one with a decreasing gain, so the PLM is then stationary
  without a projection facility. It can exceed one in the first quarters, if the data start far from
  the initial mean, and later with an endogenous gain that rises quickly.
- Every PLM, auxiliary ones included, must be an AR(1) with a constant (`hetlearn:rls:sacPlm`).
- Start: `'re_moments'` and `'equilibrium'` give the mean, variance and autocorrelation of that
  economy, `'training_ols'` and `'presample'` those of the sample. With `'user'` the mean is
  alpha/(1 - beta), the variance the one in `.R`, and the slope must lie between -1 and 1
  (`hetlearn:rls:sacStart`).
- A learning equilibrium is the same as under least squares. When there are several, where learning
  ends depends on where it starts.
- The beliefs are recorded as `alpha_<x>` = a*(1 - b) and `beta_<x>` = b, so the outputs have the
  names of 5.2.

**Kalman-filter learning (`beliefs.update = 'kf'`).** The learners believe that the coefficients of
their PLMs move around the initial values beta_0, and update them with the Kalman filter (Slobodyan
and Wouters 2012). All equations of a type are stacked, y_t = X_t*beta_t + u_t, and beta_t are the
beliefs in force in quarter t:

    beta_{t+1} - beta_0 = rho*(beta_t - beta_0) + v_{t+1},   Var(u) = Sigma,   Var(v) = V
    F_t = X_t*P_t*X_t' + Sigma,   G_t = P_t*X_t'*inv(F_t)
    b_t = beta_t + G_t*(y_t - X_t*beta_t)
    beta_{t+1} = beta_0 + rho*(b_t - beta_0),   P_{t+1} = rho^2*(P_t - G_t*X_t*P_t) + V

- `beliefs.kf.rho` (default 0.97, in [0, 1]): the persistence of the coefficients; 1 is a random
  walk.
- `beliefs.kf.sigma_v` (0.003, >= 0) and `beliefs.kf.sigma_0` (0.03, > 0): the size of the shocks to
  the coefficients and the uncertainty about the initial beliefs. With W = E[X'*inv(Sigma)*X], the
  information in one quarter of data, V = sigma_v*inv(W) and P_1 = sigma_0*inv(W). A `sigma_v` of g^2
  with `rho = 1` is close to least squares with a constant gain g (Sargent and Williams 2005).
- `beliefs.kf.errors`: `'joint'` (default) uses the covariance matrix Sigma of the errors of all
  equations of the type; `'separate'` sets its covariances to zero, so every equation is filtered on
  its own. `'joint'` stops when the errors are linearly dependent, as in a model with fewer shocks
  than learned variables (`hetlearn:rls:kfErrors`).
- Start: beta_0 are the initial beliefs, and Sigma and W come from the same moments. These are the
  RE moments (also with `'user'`), those of the learning equilibrium, or those of the training
  sample, which must have at least twice as many quarters as there are regressors and targets
  (`hetlearn:init:shortSample`). A given `.R` is not used. Regressors that are linearly dependent
  stop the run (`hetlearn:rls:kfMoments`).
- Any PLM can be used. In a quarter without data the beliefs still move back toward beta_0.
- `R_<param>` in the outputs is the variance of the coefficient (the diagonal of P).
- `rho`, `sigma_v` and `sigma_0` are hard to tell apart in an estimation. Slobodyan and Wouters
  estimate `rho` and fix the other two.

**Social learning (`beliefs.update = 'social'`).** Every learner has coefficients of its own for the
same kind of PLM, and the learners copy each other instead of running regressions (Arifovic, Bullard
and Kostyshyna 2013). In every quarter, separately for the PLM of each variable:

1. **News** (mutation). A share `probability` of the agents changes its coefficients by a random amount.
2. **Comparison** (fitness). The coefficients of an agent are judged by the squared errors that they
   would have made in the past; the one of k quarters ago has the weight memory^k.
3. **Copying** (tournament selection). The agents meet in random pairs, and both leave with the more
   accurate coefficients of the two.

The model uses the average belief of all agents.

| Option | Default | Values | Meaning |
|---|---|---|---|
| `beliefs.social.agents` | `Inf` | even whole number, or `Inf` | Number of agents. A finite number is simulated; `Inf` stands for very many agents, whose average belief and disagreement follow a formula without random numbers |
| `beliefs.social.probability` | 0.3 | (0, 1] | Share of the agents who get news about a variable in a quarter |
| `beliefs.social.size` | 0.3 | > 0 | Size of the news: the standard deviation of the change that it makes in the forecast |
| `beliefs.social.by_var.<x>` | none | > 0 | Size of the news about x, in place of `size` |
| `beliefs.social.unit` | `'error'` | `'error'`, `'model'` | Unit of the size: the standard deviation of the forecast errors that the initial beliefs make, or the units of the model |
| `beliefs.social.memory` | 0.8 | [0, 1) | Weight memory^k of the squared error k quarters ago |
| `beliefs.social.coefficients` | `'all'` | `'all'`, `'constant'` | The PLM coefficients that the agents learn; with `'constant'` the others keep their initial values |
| `beliefs.social.seed` | 0 | whole number >= 0 | Random numbers, with a finite number of agents only |

The numbers 0.3, 0.3 and 0.8 are those of Grimaud, Salle and Vermandel (2025), who simulate 300 agents. Their
size is in the units of their model, percent.

*News and comparison.* Let n be the number of learned coefficients of a PLM, M_0 the second moments of
the regressors at the initial beliefs and s the size of the news in the units of the model. The news
has the covariance matrix N = s^2*inv(M_0)/n, so for regressors of typical size it changes the forecast by
a random amount with standard deviation s. Up to a constant, the accuracy of coefficients theta is

    F(theta) = -(theta - b)'*M*(theta - b)/(1 - memory)

where b and M are the least-squares coefficients and second moments with the constant gain
1 - memory. No past data are stored, and the agents move toward b.

*Very many agents.* The beliefs are described by their average m and their covariance matrix V across
agents, and are treated as normally distributed before the copying. All agents get news with the covariance
matrix p*N, p = `probability`. For one coefficient:

    W = V + p*N,   d = (m - b)/sqrt(W)
    m_new = m - sqrt(W/pi)*erf(d)
    V_new = W*(1 - (2*exp(-d^2) + erf(d)^2)/pi)

For several coefficients the same moments are one-dimensional integrals, whose formulas are in the technical
appendix. Nothing is random, and the result does not depend on the order, the units or the origin of the
regressors. It is a smooth function of the parameters, and only the product probability*size^2 matters.

- **Speed.** After a large shift the average belief moves by about sqrt(p) times the size of the news in
  a quarter, however large the errors are. Under least squares it moves in proportion to the error. One
  outlier therefore moves the beliefs little, and a lasting shift is learned slowly.
- **Simulated agents.** With rare news most agents stay close to the best beliefs and few are far away, so
  they disagree less than the formula says; the average beliefs of the two move together. The random numbers
  depend on the seed, the quarter and the equation only, so runs with and without a shock have the same news,
  and so do all draws of a density forecast.
- **Start.** The average belief starts at the initial beliefs of any method, with the disagreement that news and
  copying lead to in quiet times. The moments behind the initial beliefs, or a given `.R`, stand for the past
  before the first quarter.
- **PLMs.** Any PLM can be used. `coefficients = 'constant'` needs one with a constant
  (`hetlearn:rls:socialPlm`). Regressors that are linearly dependent at the initial moments stop the run
  (`hetlearn:rls:socialMoments`), and so do initial beliefs that make no errors (`hetlearn:rls:socialNews`;
  `unit = 'model'` avoids this).
- **Agent types** (7.1). All types share the values of `beliefs.social`, and every type that learns socially
  has agents of its own.
- A PLM equation with missing data keeps its beliefs in that quarter: no news and no copying.
- `R_<param>` in the outputs is the variance of the coefficient across agents, the disagreement. `gain` is
  NaN.
- Estimation: `agents = Inf`, and either `probability` or `size` (8.2, 8.3).

### 4.4 Gain

The endogenous gain (`gain.rule = 'koz'`) is eq. (9) of Kostyshyna, Özden and Zhang (2024),
"Endogenous Credibility and Wage-Price Spirals", Bank of Canada Staff Working Paper 2024-14
(DESIGN 18). The function name `koz` and the options `gain.koz.*` stay as named in the code.

- `gain.rule`: `'constant'`, `'koz'` or `'decreasing'`; the name must be a function in
  `toolbox/+hetlearn/+gain/`. Every option of this section applies to `beliefs.update = 'sac'` as
  it does to `'rls'`. The Kalman filter (`'kf'`) has its own gain, which depends on the data of the
  quarter, and social learning (`'social'`) has none. Neither reads these options.
- `gain.value`: in (0, 1]; the constant gain (toolbox default 0.0585, the IJCB posterior mean)
  and the start of the endogenous gain.
- `gain.by_var.<x>`: the gain of one variable. With `'koz'` it is the start value under
  `gain.koz.structure = 'per_variable'` and is ignored with a warning under `'common'`.
- `gain.koz.mu`: the step size of the gain process ("gain on the gain"), >= 0; 0 gives the
  constant gain bit for bit.
- `gain.koz.error`: the signed error that drives the gain: `'rls'`, the one-step PLM residual,
  or `'forecast'`, the learners' expectation error (x_t minus their forecast made in t-1).
- `gain.koz.error_scale` (> 0): a factor on the error. With 1 the errors are in model units,
  percent per quarter, the units of the SW07 data and of chi. mu acts with the square of the
  factor, so a scale of 4 (annualized percent) works like a 16 times larger mu. Under the
  project baseline the gain stays within 0.047-0.052 over 1966Q1-2026Q2.
- `gain.koz.bounds`: 0 < lower <= upper <= 1, and the start gain must lie inside; a
  `gain_bound` event is logged in each quarter a bound binds.
- `gain.koz.structure`, `gain.koz.master`: one gain process for all PLM equations, driven by
  `gain.koz.master` (`''` = the first learning variable; a list = the mean of their scaled
  errors), or one process per equation driven by its own error.
- `gain.koz.gamma0`, `gain.koz.Rg0`: start values; `gamma0 = []` takes `gain.value`.

A missing error (NaN: the first learning quarter under `gain.koz.error = 'forecast'`, or a
quarter with an `rls_missing` event) leaves gamma and Rg unchanged that quarter. With
`gain.koz.master` a list, the driving error is the mean of the drivers' errors, so one missing
driver skips the update of the whole common process.

**Decreasing gain (`gain.rule = 'decreasing'`).** The k-th update of an equation (k = 1 at
`beliefs.init.date`) has gain 1/(t0 + k + 1), t0 = `gain.decreasing.t0` (>= 0, default 0;
`hetlearn:options:value` otherwise). The initial beliefs count as t0 + 1 observations, so the
first gain is 1/(t0 + 2) and the moment matrix R stays invertible for a PLM with several
coefficients. A quarter with an `rls_missing` event does not count; a gap in the database is not
such a quarter (5.2), so 2020Q1-Q3 count. The count carries on into the forecast, density draws,
evaluation origins and the Ramsey continuation, and with N agent types each learning type has its
own. `gain.value` and `gain.by_var` are not read. Learning from 1966Q1, the gain is 1/227 at
2022Q2.

With `'koz'`, `res.learning.<x>` also holds `gain_R`. The "R0 = 0.001" in Table 1 of
Kostyshyna, Özden and Zhang is the initial RLS moment matrix: to use it, set
`beliefs.init.method = 'user'` and only `beliefs.init.values.<x>.R = 0.001*eye(k)`.

### 4.5 Shares and switching

- `shares.structure`, `shares.master`: under `'universal'` one share for all learning variables,
  driven by the squared errors of `shares.master`, which is then required
  (`hetlearn:options:missing`). A list sums the squared errors, as IJCB does for inflation and
  the output gap. Every master variable must learn (`hetlearn:engine:master`).
- `shares.init_n2`: the initial learners' share at `beliefs.init.date`.
- `shares.fixed_n2`: a number or a struct by variable; required in mode `'fixed_shares'`
  (or `shares.fixed`, 7.2).
- `switching.rule`: `'discrete_choice'`, or `'bayes'`: the shares are the weights of Bayesian model
  averaging, and intensity, memory, inertia and performance are not read (7.2). Another name must be
  a function in `toolbox/+hetlearn/+switching/`.
- `switching.bayes.forgetting` (default 1, in (0, 1]) and `switching.bayes.prior_obs` (10, > 0): read
  by `'bayes'` only (7.2).
- `switching.intensity`: chi, >= 0. It multiplies squared forecast errors. IJCB's data and the
  three packages' model variables are in percent per quarter, so IJCB's 0.51 applies as
  estimated; the project baseline sets 2. For annualized data divide chi by 16 for the same
  switching.
- `switching.memory`: omega, in [0, 1) (IJCB sec. 4 text; Table 1 mean 0.62).
- `switching.inertia` (default 0, in [0, 1)): the fraction of agents who keep their type in a
  quarter whatever its fitness (7.2).
- `switching.performance`: `'squared_error'` (default), or `'score'`: fitness from
  100/(1 + abs(error)), the score of the laboratory experiments (7.2).

`switching.inertia`, `'score'` and `'bayes'` also work with the default pair of RE agents and
learners. They take the N-type path of the engine, so they are refused with Ramsey policy and the
inversion (7.8).

The squared errors enter unscaled. With zero future shocks both fitness measures decay, so the
learners' shares drift toward 0.5 by construction (there is no cost term for RE).

### 4.6 Projection facility

The facility is the toolbox's only stabilizing device. PLM is the learners' forecasting rule; ALM
is the model with the current beliefs and shares in it.

- `'plm_alm'`: check each PLM block, then the ALM. A block whose candidate beliefs have a root
  above 1 in modulus (AR(1): abs(beta) > 1) keeps its previous beliefs; the other blocks update.
- `'alm'`: check the ALM only; PLMs may be explosive while the model stays stable. If the model
  with the new beliefs has no stable solution, every belief goes back to its value before this
  quarter's update.
- `'none'`: no restriction; a quarter that must be simulated without a solution stops the run.
  The run is logged as an error, not moved to another facility.

Details:

- **PLM block:** PLM equations linked through their regressors. A VAR is one block, an auxiliary
  PLM belongs to the block that uses it, separate AR(1)s are separate blocks.
- **Shares kept as the last step.** If the model is still unstable with every belief at its
  previous value, `'alm'` and `'plm_alm'` also keep last quarter's model shares for one quarter
  (event `projection_alm_shares`). Switching carries on underneath: the fitness and the
  discrete-choice shares `n1`, `n2` keep updating, the next quarter tries the new shares again,
  and `n1_model` records the share actually in the model.
- **Stops.** `'alm'` and `'plm_alm'` stop with `hetlearn:engine:almUnstable` only when there is
  no earlier solved model to fall back on (the initial beliefs and shares are unstable at the
  first check). Under `'none'` a quarter without a solution stops with
  `hetlearn:engine:noSolution` (date, stage, shares, each PLM block's largest root, IRIS flag).
  Exception: an anchored model in which every forward-looking variable learns has no leads, so
  under `'none'` it is simulated as it is (`explosive` events).
- **Every stage.** The same rules apply in the history (the model is solved each quarter only for
  the ALM check; `res.meta.history_alm_check_s` gives the time, 3-10 s for SW07), the inversion,
  the forecast, density draws, the evaluation and Ramsey runs. Mode `'rational'` skips the check.
- **Kalman-filter learners.** All equations of such a type share one covariance matrix, so a refused
  PLM block refuses the update of the whole type; the event's detail says so.
- **Social learners.** With a refused PLM block the beliefs of all agents about its variables stay as they
  were. Those about other variables move on.
- **Level-k types** (7.1). The forecast of a level comes from the solution of an economy of its own.
  If one of these economies has no unique stable solution with the new beliefs, every belief goes back
  to its value before this quarter's update, and the forecasts of the levels with it (event
  `projection_level`). At the start of a run, and under `'none'`, the run stops
  (`hetlearn:engine:levelNoSolution`).
- The endogenous gain updates from the forecast error whatever the facility does.

### 4.7 History before the forecast origin

- `history.learn`: `false` makes the initial beliefs apply at the origin. `'inversion'` and
  `'kalman'` need `true`.
- `history.start`: the first quarter that the filter reads, in every mode; `[]` = the first quarter
  of `spec.filter_range`. The data have to begin by then (error `hetlearn:re_filter:start`). Two
  uses: a history that starts later, and a run with the history of an estimation, for which
  `hetlearn.at_estimates` sets it (8.6).
- `history.mode`: `'re_smoother'` (learning on the RE-smoothed history); `'inversion'` (the
  history backed out with the learning model, one quarter at a time, observables exogenized and
  shocks endogenized; it does not take N agent types or transforms); `'kalman'` (a time-varying
  Kalman filter of the model in force each quarter, 7.6). `'hetero_filter'` is a reserved name:
  error `hetlearn:options:notImplemented`, pointing to `'kalman'`.
- `history.kalman.init`: `'kalman'` only (7.6).
- `history.re_states`: `'re_smoother'` only; with `'inversion'` and `'kalman'` it is an error
  (`hetlearn:options:value`). Source of the RE agents' forecasts, the learners' data and the
  realized values in the fitness errors: the two-sided Kalman smoother (`'smoothed'`) or the
  one-sided filter (`'filtered'`, x_{t|t}, data up to t).
- `history.inversion.start`: `[]` = `beliefs.init.date`. `history.inversion.shocks`: `{}` =
  every transition shock; at least as many shocks as observables.
- `history.realtime`: the RE filter on data up to the origin only (no look-ahead). It takes
  effect only under `'re_smoother'` and is ignored under `'kalman'` and `'inversion'`, whose
  histories are one-sided by construction (the full-sample RE filter only supplies their
  starting state).

**RE states.** Under `'smoothed'` the RE agents' forecast made in t comes from states estimated
with data after t, which helps them in the fitness race. `'filtered'` removes that hindsight. For
an observed variable the two settings agree (SW07 inflation outside 2020Q1-Q3), so the option
moves the RE forecasts and, in the 2020Q1-Q3 gap, the learners' data, where the filtered value is
the RE prediction and the RE error is 0 (with `re_info = 'lagged'` from the second quarter of the
gap on). The forecast still starts from the smoothed state;
`history.realtime = true` makes that state real time too, so `'filtered'` with `realtime = true`
is the fully real-time setup.

**Inversion accuracy.** The SW07 figures in DESIGN 15 (the RE inversion reproduces the
RE-smoothed shocks to 2.1e-13 over 1966Q1-2026Q2) were measured with the 2020Q1-Q3 quarters still
in the data (1.2). The inversion has nothing to exogenize in those quarters and backs out zero
shocks, so it equals the RE smoother only up to 2019Q4; `test_inversion` S1 checks it there
(below 1e-8).

### 4.8 Shocks and conditions

- `shocks.range`: the quarters that get smoothed shocks; `[]` = the horizon, and dates outside
  it are ignored.
- `shocks.add`: `{{'em', qq(2022,3), -0.25}, ...}` (name, dates, values; values scalar or one per
  date), added on top.
- All shocks are unanticipated: every quarter is a new simulation.

`cfg.conditions` is a struct array, one element per variable-shock pair (`[c1, c2]` for several),
and replaces the inherited value as a whole:

| Field | Values | Meaning |
|---|---|---|
| `variable` | name | Transition or measurement variable to put on a path, e.g. `'robs'`, `'ms'` |
| `shock` | name | Shock that adjusts to hit it |
| `dates` | dates, or `[start, end]` | Quarters of the condition, inside the horizon. Two dates are always read as a range |
| `values` | number or vector | Targets (scalar or one per date) |
| `type` | `'level'` (default), `'delta'` | The target is the value itself, or the value added to a reference path |
| `reference` | `'self'` (default) or a scenario id | For `'delta'`: the same scenario without conditions, or another scenario's path |

A variable conditioned twice in one quarter is an error. With more endogenized shocks than
targets, the smallest shocks in standard-deviation units are used
(`engine.conditions_weighting = 'std'`).

### 4.9 Monetary policy (Ramsey)

- `policy.mode = 'ramsey'`: optimal policy from the origin. It needs `spec.policy`, and it is not
  supported with `expectations.re_info = 'lagged'` or on the N-type path (7.8).
- `policy.type`: `'commitment'`; discretion is indeterminate in IRIS for SW07.
- `policy.loss`: non-negative weights by `spec.policy.targets` name (SW07, in
  `models/sw07/model_spec.m`: `pinf` = `4*pinf`, `ygap` = `y - yf`, `r` = `4*r`,
  `dr` = `4*(r - r{-1})`). Replaced as a whole: targets left out get weight 0.
- `policy.discount`: `[]` = `spec.policy.discount` (SW07: `'$cbetabar$*$cgamma$'`, 0.99756), or a
  number in (0, 1].
- `policy.loss_horizon`: `[]` = the forecast horizon. A longer one continues the scenario with
  zero shocks and no conditions.

Every run of a package with `spec.policy` reports its loss with the `policy.loss` weights
(`results/<id>/loss.csv`), so rule and Ramsey runs compare on the same weights. The Ramsey plan
starts at the origin with zero Lagrange multipliers; with learning, the planner re-optimizes each
quarter with the current beliefs and shares.

### 4.10 Density forecasts

- `density.shocks`: required when `density.enabled` (`hetlearn:options:missing`).
- `density.sigma` (`density.method = 'normal'` only): `'calibrated'` (the model's `std_<shock>`) or `'smoothed'` (the sample
  standard deviation of the RE-smoothed shocks over `density.sigma_range`, `[]` = the filter
  range).
- `density.method = 'bootstrap'` resamples whole quarters of smoothed shocks; `density.demean`
  demeans the pool first.
- `density.fast_path`: in mode `'rational'` without conditions, one linear simulation per draw.
- `density.keep_draws`: store every draw in `density.mat`.

Draws come on top of the scenario's own shocks and conditions. With learning, each draw re-runs
the quarter-by-quarter forecast, so beliefs and shares respond to the drawn shocks. On SW07 an RE
density of 500 draws takes about 30 s on the fast path; a learning density takes about 0.7 s per
draw.

### 4.11 Engine

- `engine.step`: `'fast'` takes each one-quarter step from the cached state-space solution, equal
  to IRIS `simulate` to about 1e-12 and two to three times faster (about 20 times with the
  observables exogenized, as in the inversion); `'iris'` uses IRIS `simulate` itself.
- `engine.conditions_weighting`: with more shocks than targets, the minimum norm in
  standard-deviation units (`'std'`) or unweighted (`'none'`).

### 4.12 Removed options and option errors

Setting a removed option stops the run with `hetlearn:options:removed`; the message names the
replacement.

| Removed | Use instead |
|---|---|
| `projection.max_root`, `projection.method`, `projection.scope`, `projection.on_failure` | `projection.facility` |
| `switching.error_scale`, `switching.error_scale_ref` | none: squared errors enter unscaled |
| `beliefs.kf.gamma`, `beliefs.kf.s2` | `beliefs.kf.rho`, `.sigma_v`, `.sigma_0`, `.errors` (4.3) |
| `gain.decreasing.n0` (an earlier form of the decreasing gain, 1/(k - 1 + n0)) | `gain.decreasing.t0`: the gain 1/(t0 + k + 1) of 4.4 |
| `switching.costs`, `switching.fitness`; a model-implied `switching.intensity` such as `'model:bma'` | a number >= 0; the normalized fitness of 4.5 |
| type fields `variant`, `info`, `variables`, `cost`; a second type of kind `'re'` (`hetlearn:options:types`) | the type fields and kinds of 7.1 |
| transform kinds `'wedge'` and `'partial_adjustment'`; transform fields `profile` and `factor` | the transform kinds of 7.3 |

The rule terms `dn` and `re1(...)` are no longer accepted either; the rule parser rejects them
(7.1). A merged option tree saved by an older version (`res.cfg`) still
loads: removed fields at their old off values are dropped.

| Identifier | Cause |
|---|---|
| `hetlearn:options:unknown` | A name that is not in the defaults; the message gives the full option path |
| `hetlearn:options:type` | Wrong type, e.g. a struct where a value is expected |
| `hetlearn:options:value` | A value outside its list or range |
| `hetlearn:options:missing` | `'fixed_shares'` without `shares.fixed_n2`, `'universal'` without `shares.master`, `'training_ols'` without `beliefs.init.training_range`, density without shocks |
| `hetlearn:options:unsupported` | A combination that is not supported: Ramsey policy with `re_info = 'lagged'`; an option of the N-type path (7.8) with Ramsey policy or the inversion; level-k types with transforms, or on a learned PLM that may become explosive (7.1) |
| `hetlearn:options:removed` | A removed option (tables above) |
| `hetlearn:options:types`, `hetlearn:options:transforms` | An invalid `expectations.types` or `expectations.transforms` entry |
| `hetlearn:options:notImplemented` | `history.mode = 'hetero_filter'` |
| `hetlearn:options:noEffect` (a warning) | A setting that the other options leave unread, e.g. `shares.fixed_n2` with mode `'switching'`, `beliefs.kf` without an update `'kf'`, `beliefs.social` without an update `'social'`, `switching.bayes` without the rule `'bayes'`, or `switching.inertia` with it; the `gain` of a type that learns with `'kf'` or `'social'`; `shares.init_n2` with types other than RE and BR; a learning mode without learning variables; a name in `gain.by_var`, `beliefs.social.by_var` or `shares.fixed_n2` that no learned variable has |

Free-form subtrees, merged without name checks: `param_values`, `beliefs.init.values`, `beliefs.plm.by_var`,
`beliefs.plm.derived` (must hold strings), `beliefs.social.by_var`, `gain.by_var`, `shares.fixed_n2` (as a struct),
`shocks.add`, `report`. Replaced as a whole, not merged: `conditions`, `policy.loss`,
`expectations.types`, `expectations.transforms`, `shares.init`, `shares.fixed`. A `policy.loss`
struct without `dr` therefore gives `dr` weight 0.

---

## 5. Outputs

### 5.1 `results/<id>/`

| File | Content |
|---|---|
| `results.mat` | `res`: `.cfg` (merged options), `.paths` (databank from the filter start to origin + H: the RE history, then the scenario; every variable and shock), `.learning`, `.events`, `.state`, `.dates`, `.meta` (run times, IRIS version, hashes, filter fit, collapse test, `history_alm_check_s`), `.loss` (packages with `spec.policy`), `.kalman` (Kalman history) |
| `observables.csv` | date and every observable, filter start to origin + H, model units |
| `paths.csv` | date and every transition variable, horizon |
| `learning.csv` | long: date, variable, field, value (fields in 5.2) |
| `events.csv` | date, type, variable, detail, stage (5.2) |
| `compare_<id>.csv` | this run minus `<id>`, observables, horizon, model units (`compare_with`) |
| `loss.csv` | target, expression, weight, contribution, share, discount, horizon, continuation, mode, type; one row per target and a total row |
| `density.mat` | variable `density`: quantiles, means, standard deviations and point forecasts of every summarized series, draw information, events (draws if kept); not inside `results.mat` |
| `density_quantiles.csv` | variable, date, quantile, value_model, value_report |
| `density_events.csv` | one row per draw: draw, status, projection_plm, projection_alm, projection_alm_shares, explosive_events, rls_missing, shares_nan, gain_bound, projection_level (with level-k types only), max_abs, message |
| `decomposition.csv` | after `hetlearn.decompose`: scenario, date, variable, component, value_model, value_report, label (with `total` rows) |
| `decomposition_check.csv` | app 6 only (`run_applications`): scenario, method, additivity_maxerr, recon_maxerr, n_solve, n_backward, runtime_s |
| `kalman_errors.csv` | `history.mode = 'kalman'` only: date, number of observables, log-likelihood contribution, and the error, prediction and variance of each observable |

A run without density deletes density files left by an earlier run of the same id.

### 5.2 Learning fields, share names, events

`res.learning.<x>` (one per PLM target, auxiliary PLMs included) holds IRIS Series, also in
`learning.csv`:

- beliefs, named like the model parameters: `alpha_<x>`, `beta_<x>` for an AR(1) with constant;
  `alpha_<x>` and `beta_<x>__<u>_l<lag>` for other PLMs (e.g. `beta_pinf__ygap_l1` in
  `v2_var3`);
- `R_<param>`: the diagonal of the RLS moment matrix (with `beliefs.update = 'kf'` the variances of
  the coefficients, with `'social'` their variances across agents);
- `gain` (and `gain_R` with `gain.rule = 'koz'`); `gain` is NaN with `'kf'` and `'social'`;
- for learning variables also `n1`, `n2`, `n1_model`, `zetaRE`, `zetaBR` (fitness), `FE_RE`,
  `FE_BR` (squared one-step errors), `fRE`, `fBR` (one-step forecasts).

Share names. Type 1 is the RE agents, type 2 the learners (`BR` in option and variable names);
the shares sum to 1.

| Name | Where | Meaning |
|---|---|---|
| `shares.init_n2`, `shares.fixed_n2` | options | Learners' share |
| `n1_<x>`, `n2_<x>` | model parameters | RE agents' and learners' shares of x's expectation in the model |
| `n1`, `n2` | `res.learning.<x>` | Discrete-choice shares computed at the end of each quarter (diagnostic unless the mode is `'switching'`) |
| `n1_model` | `res.learning.<x>` | RE share in the model that quarter (= `n1` of the quarter before under switching, unless the facility kept the shares) |
| `n2_model`, `n2_model_<x>` | summary CSVs, density outputs | 1 - `n1_model`: the learners' share in the model |

Event types (`events.csv`; column `stage` = `history`, `inversion`, `kalman` or `forecast`):

| Type | Meaning |
|---|---|
| `projection_plm` | `'plm_alm'`: a PLM block's candidate beliefs had a root above 1; that block kept its beliefs (detail names the block and the root) |
| `projection_alm` | The model with the new beliefs and shares had no stable solution; every belief went back to its value before this quarter's update |
| `projection_alm_shares` | Still unstable with the old beliefs: last quarter's model shares stayed in force for this quarter |
| `projection_level` | An economy of a level-k type had no unique stable solution with the new beliefs; every belief, and the forecasts of the levels, went back to their values before this quarter's update (4.6) |
| `explosive` | A model without leads was simulated by the backward simulator without a stable IRIS solution |
| `rls_missing` | A value the PLM equation needs is not finite; that equation kept its beliefs. A gap in the database does not cause it: the learners watch model variables, which every history mode fills with model values. With `'kf'` the equation adds no information that quarter, and the beliefs still move back toward the initial ones. With `'social'` the agents get no news about that variable and copy nobody |
| `shares_nan` | The discrete choice, or Bayes' rule, gave non-finite shares; the previous fitness and shares were kept |
| `gain_bound` | The endogenous gain hit a bound of `gain.koz.bounds` |

### 5.3 `results/eval_<name>/`

For every origin `hetlearn.evaluate` sets the origin and horizon, zero future shocks, no
conditions, no density, no comparisons and a real-time RE filter (data up to the origin), so only
the expectations side of a variant's scenario file matters.

| File | Content |
|---|---|
| `errors_long.csv` | variant, origin, target, h, variable, actual, forecast, error (actual minus forecast, report units) |
| `metrics.csv` | sample, variant, variable, h, n, rmse (root mean squared error, RMSE), me (bias), mae; sample `full` and each subsample |
| `relative_rmse.csv` | sample, variant, benchmark, variable, h, n, rmse, rmse_benchmark, relative_rmse |
| `dm.csv` | sample, variant, benchmark, variable, h, n, mean_loss_diff, dm_stat, p_value, kernel (Diebold-Mariano (DM) test with the Harvey, Leybourne and Newbold (1997) correction; uniform kernel, Bartlett fallback where the variance is not positive) |
| `settings.mat` | `settings`: variants, origins, horizon, benchmark, subsamples, failed runs, events per run; the merged file of `run_applications` also coverage, parts, DM kernel and fallbacks |
| `parts/eval_<variant>_p<k>/` | `run_applications` only: one folder per part (`_p<k>of<K>` with another K), same files |

### 5.4 Units

- Model units: percent quarter on quarter; the policy rate in percent per quarter; SW07 hours
  100 x log. Reports multiply by `spec.report.scale` (4 annualizes).
- ijcb3: `pinfobs`, `robs` in percent per quarter (scale 4), `yobs` in percent of trend output
  (scale 1). as07: `dy` in percent quarter on quarter (scale 4); `pinfobs`, `robs` already in
  percent a year (scale 1).
- Report units = model units x scale: the summary CSVs, `errors_long.csv`, the `value_report`
  columns. Learning fields are in model units.

### 5.5 Estimations

`hetlearn.estimate` writes `estimation.mat`, `estimates.csv` and four more files to
`results/<id>/`, next to the files of a run with the same id; the table is in 8.6.

---

## 6. Practical notes

### 6.1 Parallel sessions

Run one group first so that the model caches in `models/sw07/generated/` exist. Two sessions
must never write the same `results/<id>/` or the same evaluation part. A `compare_with` target
without results is run first, so every target needs its results before parallel sessions start.
Each session should use one thread (`maxNumCompThreads(1)` as its first command): the matrices are
small, and several threads per session slow each other down. With six sessions on 16 processor cores
the SW07 runs of a test took 50 seconds with one thread each and about three minutes with MATLAB's
default. One PowerShell window per session, each with its own log file:

```powershell
& "C:\Program Files\MATLAB\R2025a\bin\matlab.exe" -batch "maxNumCompThreads(1); try, cd('<project root>'), run_applications('eval_part', {'e01_re', 'e02_learn'}, 1:6), catch e, disp(getReport(e)), exit(1), end" -logfile eval_s1.log
```

- **Evaluation:** split the variants (or the parts) over the sessions with
  `run_applications('eval_part', variants, parts)`, then run `run_applications('eval_merge')`
  once all have finished; the merge checks that the parts cover every origin exactly once and share
  the horizon and real-time setting. It does not see a change of the scenario options: after a
  change of the project baseline, all parts are rerun.
  Keep variants with the same PLM on different parts until their real-time filter caches exist.
  A slow variant can be cut finer: `run_applications('eval_part', 'e09_var12', 7:12, 12)` runs
  parts 7-12 of 12 (folders `eval_e09_var12_p<k>of12`); each variant's parts only need to cover
  its origins once. The merge reads every part folder in `results/eval_sw07_v3/parts/` and stops
  on a part with another horizon or overlapping origins, so that folder must be moved aside before
  a rerun with other origins, horizon or variants.
- **Densities:** `run_applications({'a5_markup_re', 'a5_demand_re'})` first (about 1 min), then
  `run_applications('a5_markup_learn')` and `run_applications('a5_demand_learn')` in two
  sessions.

### 6.2 Caches: `models/<name>/generated/`

| File | What it is |
|---|---|
| `<name>_ext_<tag>.model`, `<name>_ext_<tag>_meta.mat` | Extended model and its metadata; tag `ar1` for the default PLM, else `p` and 8 hex digits of the PLM spec's MD5 hash |
| `<name>_ext_<tag>_relag.model`, `_relag_meta.mat` | The same with RE expectations on information up to t-1 (`expectations.re_info = 'lagged'`, generator version 5); its RE filter caches are separate and also hold the one-step predictions |
| `<name>_ext_n<hash>.model` | Runs with agent types or transforms (7.1) |
| `<name>_norm.model` | Only when the source needs notation changes: the source in IRIS notation (reference of the collapse test) |
| `refilter_<hash>.mat` | Full-sample RE filter; key: extended model text, parameters, `spec.assign`, database file bytes, filter range |
| `refilter_rt_<end>_<hash>.mat` | Real-time RE filter per end date (evaluation, `history.realtime`); per PLM spec and RE variant; about 1,850 files for SW07 |

Nothing here goes stale. The metadata of an extended model hold hashes of the model text (with
the files it includes), the PLM spec, `spec.assign` and the policy section, and they are compared
at every load; a filter cache has everything it depends on in its key.
Delete a file, or the folder, only to force a rebuild; the next run is slower. A filter cache
also holds the filtered databank (`H.filtered`). A cache written by an older version has none:
the first run that reads it filters again and rewrites it under the same name, with the same
smoothed history. Two sessions should not refresh the same file at once, so one session runs
first before parallel ones.

### 6.3 Tests

- **The tests do not read the project baseline.** `tests/scenarios/master_options.m` holds the
  toolbox defaults (`hetlearn.defaults()`); `run_tests` and the SW07 suites put
  `tests/scenarios/` first on the path, and `run_tests` stops if `master_options` resolves
  elsewhere. A suite run on its own needs `addpath('tests/scenarios')`. The test scenarios
  `tsw07_*` also pin the settings the project baseline changes (`model_params = ''`, constant
  gain, `re_info = 'current'`, `re_states = 'smoothed'`, facility `'plm_alm'`). Run the tests in
  a MATLAB session of their own, since project runs in the same session would pick up the test
  settings.
- **Stored references.** `test_inversion` S3b, `test_gain` G14, `test_re_states` S1,
  `test_re_info` T6b and `test_br_regression` compare with `tests/reference/` and allow 1e-9: the
  number of threads and the processor change results by about 1e-12.
- `run_tests` runs the 30 suites in `tests/run_tests.m` (580 checks), 35 to 50
  minutes in one session that starts with `maxNumCompThreads(1)`. The suites of the further
  expectation rules are `test_kalman`, `test_ntypes`, `test_learning_rules`, `test_heuristics`,
  `test_level_types`, `test_social`, `test_transforms`, `test_anchor` and `test_br_regression`. `test_estimation` is the suite of
  section 8; `test_estimation('tools')`, `('toy')`, `('estimate')` and `('packages')` run its parts.
- Four suites compare rules with independent calculations and with published results, and take the
  names of their parts in the same way. `test_learning_rules` (`'unit'`, `'toy'`, `'published'`)
  covers sample autocorrelation and Kalman-filter learning, among them the learning equilibria of
  Hommes and Zhu (2014) and of Hommes, Mavromatis, Özden and Zhu (2023). `test_heuristics`
  (`'published'`, `'toy'`, `'types'`, `'bayes'`) covers rules with own past forecasts and learned
  means, the options of single types, and Bayesian weights; it reproduces the asset market of
  Anufriev and Hommes (2012), the weights in Assenza et al. (2021) and Table 1 of Evans, Honkapohja,
  Sargent and Williams (2013). `test_level_types` (`'formulas'`, `'toy'`, `'runs'`, `'uses'`,
  `'estimate'`, `'options'`) covers level-k agents and results of Evans, Gibbs and McGough (2025). `test_social`
  (`'unit'`, `'toy'`, `'uses'`, `'published'`) covers social learning, among others the model solution and the
  algorithm of Grimaud, Salle and Vermandel (2025) and variances in their Table 1. No
  published number for the Kalman filter can be computed without the authors' files, so the filter is
  checked against independent filters.
- A subset: `run_tests({'test_options', 'test_rls', 'test_switching'})`. `test_re_info` alone
  takes about 8 min; `test_re_info('toy')`, `('sw07_model')`, `('sw07_runs')` and
  `('sw07_stages')` run its parts. Its Dynare check reads stored impulse responses
  (`tests/reference/re_info_dynare_irfs.mat`); `tests/models/dynare/run_dynare_check.m` remakes
  them in a session without IRIS (Dynare 4.6.1, run outside OneDrive-synced folders, where
  Dynare can fail).
- `run_tests({'test_generator'})` runs in a MATLAB session of its own.
- `test_decompose`'s SW07 part reads outputs of `test_inversion` in `tests/output/results/`, so
  `test_inversion` runs first (`run_tests` orders them so).
- The tests never read `scenarios/` or `results/`: they use `tests/toy_nk/`,
  `tests/scenarios/tsw07_*.m` and `models/sw07/`, and write `tests/output/results/` and
  `tests/toy_nk/generated/`.
- `tests/scenarios/make_reference.m` rewrites `tests/reference/tsw07_switch_pinf_iris.mat` and
  `tsw07_switch_pinf_fast.mat` (the default `'fast'` step, compared exactly by
  `test_re_states`). It is run only after a deliberate change of the engine or the defaults.

### 6.4 Known caveats

- **Anchored RE under Ramsey (open design question).** Anchored agents forecast with the RE
  solution under the Taylor rule, also in mode `'rational'`, so `a4_ramsey_<w>_re` are not RE
  Ramsey plans. The RE Ramsey benchmark is `a4_ramsey_<w>_re_mc` (model-consistent RE agents;
  rows `RE_model_consistent` in `app4_losses.csv`). In the `_learn` files the anchored RE agents
  still forecast with the Taylor-rule solution.
- **Model-consistent RE with many learning variables** can lose the stable solution. On SW07
  with all 12 variables learning, such a run completes only because the facility keeps the
  model shares: under `'plm_alm'` the origin's shares stay in force in all 16 forecast quarters.
  `events.csv` shows `projection_alm_shares` for such a run, so check it before reading the run.
- **Zero future shocks:** the shares drift toward 0.5 by construction (4.5).
- **Scenario names** are function names on the path; keep them unique (`which -all <name>`).

---

## 7. Further expectation rules

The options of this section let a scenario replace the two agent types (RE agents and AR(1)
learners) by a population of forecasting types, set their initial or fixed shares and how the
shares move, and transform the expectations the model uses. Every option is off by default, and a
scenario that sets none of them runs the two-type code unchanged (`tests/test_br_regression.m` checks
that its results do not change, to 1e-9). The website's Further expectation rules page
(`docs_site/options/further-expectation-rules.md`) has the formulas, the thirteen scenario files
with their sources and the results. The technical appendix covers the learning recursions that work
with two types and the Kalman history. This section gives the checks, the stages each option
supports and the outputs.

| Extension | Options |
|---|---|
| N agent types | `expectations.types`, kinds `'re'`, `'plm'`, `'rule'`, `'re_mean'`, `'level'` (7.1) |
| Shares over N types | `shares.init`, `shares.fixed` (7.2) |
| Inertia and scores in the discrete choice | `switching.inertia`, `switching.performance` (7.2) |
| Bayesian model averaging | `switching.rule = 'bayes'`, `switching.bayes` (7.2) |
| Forecast transforms | `expectations.transforms`, kinds `'multiplier'`, `'diagnostic'`, `'myopia_anchoring'` (7.3) |
| Generalized anchor | type kind `'re_mean'`; `hetlearn.anchor_coefficients` (7.5) |
| Learning rules | mean-only PLM (`beliefs.plm.by_var`); the constant and endogenous gains of 4.4; `beliefs.update = 'sac'`, `'kf'` and `'social'` (4.3) (7.4) |
| Kalman history | `history.mode = 'kalman'`, `history.kalman.init` (7.6) |

The thirteen scenarios are `scenarios/sw07/br_portfolio/br<NN><x>_<name>.m`. Each is
`cfg = a1_learn();` plus the lines of 7.7, so it inherits the project baseline (1.4).
`run_br_app1('run')` runs them in Application 1 with `a1_re` and `a1_learn`;
`run_br_portfolio('irf')` and `('rmse')` add their impulse responses and Kalman histories;
`('csv')` writes `results/br_portfolio/`.

### 7.1 Agent types: `expectations.types`

A struct array, or a cell array of structs, one struct per type:

| Field | Values | Meaning |
|---|---|---|
| `name` | letters and digits, starting with a letter; required; unique | Suffix of the type's forecast `<x>_exp1_<name>` and share `n_<name>_<x>` |
| `kind` | `'re'`, `'plm'`, `'rule'`, `'re_mean'`, `'level'`; required | The RE forecast (only the type named `RE`); a learned PLM; a linear rule (below); the RE forecast plus a learned mean of its own error (7.5); level-k agents (below) |
| `rule` | text, or `struct('expr', <text>, 'params', struct(...))` | `'rule'` only, required |
| `plm` | a shorthand such as `'ar2'`, or a struct with fields of `beliefs.plm` | `'plm'` only: the type's own PLM. A shorthand replaces `beliefs.plm`, a struct is merged over it; its `default` also goes before an inherited `by_var` and `var` |
| `update` | `'rls'`, `'sac'` (`'plm'` only), `'kf'`, `'social'`, `'fixed'` | The type's own `beliefs.update`: `'plm'`, `'re_mean'`, and rules with the term `mean` |
| `gain` | struct with fields of `gain`, e.g. `struct('rule', 'decreasing')` | The type's own gain options, merged over `gain`; its `value` also goes before an inherited `by_var` and `koz.gamma0`; the same kinds |
| `base` | name of a type | `'level'` only, required: the type that is level 0 |
| `k` | whole number >= 1 | `'level'` only, required: the level |

A field that does not belong to the kind is an error (`hetlearn:options:types`). Everything else,
and `plm`, `update` and `gain` where a type leaves them out, comes from the global options:

| Kind | Takes |
|---|---|
| `'re'` | `expectations.re_variant`, `expectations.re_info` |
| `'plm'` | `beliefs.info`; `beliefs.plm`, `beliefs.update`, `gain` unless it has its own |
| `'rule'` | `beliefs.info`; with the term `mean` also `beliefs.update` and `gain` unless it has its own |
| `'re_mean'` | the RE type's variant and information; `beliefs.update` and `gain` for its learned mean, unless it has its own |
| `'level'` | `expectations.re_info`; it has no beliefs of its own |

A type that learns only a mean reads an inherited `beliefs.update = 'sac'` as `'rls'`: the recursion
of the mean is the same. With `beliefs.init.method = 'user'`, the entry
`beliefs.init.values.<x>__<type>` holds for one type and goes before the entry `<x>`; the learned
mean of a rule reads the former only.

Rules of the population:

- Every type forecasts every learning variable (`expectations.variables`). The share groups follow
  `shares.structure` (4.5): one per learning variable, or one for all under `'universal'`.
- The RE type is always generated. When the list does not name it, it has share 0 and stays
  outside the logit, and it is still the RE limit that the RE filter and the history use. Only
  the type named `RE` can be of kind `'re'`, and it must be.
- Modes: `'rational'` puts share 1 on the RE type; `'learning'` share 1 on the single non-RE
  type (an error when there are several); `'fixed_shares'` takes `shares.fixed` (struct by type
  name) or the two-type shorthand `shares.fixed_n2`; `'switching'` uses 7.2.
- Writing the default pair out, `{struct('name', 'RE', 'kind', 're'), struct('name', 'BR',
  'kind', 'plm')}`, takes the N-type generator and engine and gives the two-type results
  exactly (`test_ntypes` R3, `test_kalman` K6).

Generated file: `models/<name>/generated/<name>_ext_n<hash>.model` (generator version 6; 7 with
transforms; 8 with `'re_mean'` types; 9 with `'level'` types and the rule terms `self{-k}` and
`mean`).

**Rule syntax.** A rule is a linear expression in these terms (`hetlearn.plm.rule_terms`):

| Term | Meaning |
|---|---|
| `x{-k}` | The variable being forecast, k quarters back (k >= 1 under `'lagged'` information). The same rule applies to every learning variable |
| other transition variables, with lags (`y{-1}`) | As written, with the same lag rule |
| `self{-k}` | The type's own forecast made k quarters earlier, k >= 1; `self{-1}` gives adaptive expectations |
| `mean` | The mean of the variable that the type learns with its gain, without a lag; belief series `alpha_<x>__<type>`. With `gain.rule = 'decreasing'` it is the average of the data so far, the initial mean included |
| numbers, `+ - * / ( )` | As written |
| named constants | The fields of `params` in `struct('expr', <text>, 'params', struct(...))` |

Rules take no functions. Without the term `mean` a rule type learns nothing: it has no PLM and no
beliefs. Its forecast enters fitness like any other type's. In the first quarters of a run
`self{-k}` is the value of the rule in the filtered history, with the initial belief about the mean. Where
that history has no such value, it is the last value of the variable known at that time.

**Level-k types.** An agent of level k forecasts with the law of motion of the economy in which every
agent is of level k - 1 (Evans, Gibbs and McGough 2025). Level 0 is another type of the list, named
in `base`:

```matlab
cfg.expectations.types = {struct('name', 'RE', 'kind', 're'), ...
    struct('name', 'L0', 'kind', 'rule', 'rule', 'mean'), ...
    struct('name', 'L1', 'kind', 'level', 'base', 'L0', 'k', 1), ...
    struct('name', 'L2', 'kind', 'level', 'base', 'L0', 'k', 2)};
```

At the end of every quarter, with the new beliefs of level 0, the economy in which all agents are of
level 0 is solved. Its forecast of x_{t+1} is the rule of level 1. The economy in which all agents
are of level 1 is solved next, and so on up to the highest level. The coefficients of these forecasts
are parameters of the model and are in force in the next quarter, like the beliefs they come from.
For one variable and a level 0 that forecasts the constant a:

    x_t = d + b*E_t x_{t+1} + shock
    level k forecasts T^k(a),   T(a) = d + b*a

If `abs(b) < 1`, the levels approach the RE forecast. Otherwise they move away from it, from one side
to the other if b is below -1. Level k takes no account of news about more than k quarters ahead, so
announcements for the distant future have less effect than under RE. Variables that do not learn keep
rational expectations in each of these economies.

- Level 0 can be a learned PLM, a rule, the RE type or a `'re_mean'` type, but not another level type
  or a rule with `self{-k}`. With the RE type as level 0 every level equals RE.
- A learned PLM as level 0 needs `projection.facility = 'plm_alm'` (`hetlearn:options:unsupported`):
  otherwise it may become explosive, and every level above would build on it. Beliefs that never
  change (`'fixed'`) need no facility, but should be stationary themselves.
- Level types and `expectations.transforms` exclude each other (`hetlearn:options:unsupported`). The
  model must be linear without log variables.
- 4.6 says what happens when an economy of a level has no unique stable solution.
- With a learned AR(1) as level 0 and levels 1 to 3 on it, inflation in the SW07 forecast from the
  2022Q2 peak falls below zero before it settles; `br01_level_k` therefore uses a learned mean.

### 7.2 Shares over N types

In each share group with types k = 1..N:

    U_k,t = omega*U_k,t-1 - (1 - omega)*FE_k,t
    n_k,t = delta*n_k,t-1 + (1 - delta)*exp(chi*U_k,t) / sum_j exp(chi*U_j,t)

chi is `switching.intensity` (a number >= 0), omega `switching.memory` (in [0, 1)) and delta
`switching.inertia` (in [0, 1), default 0), as in 4.5 and the same for every group. With delta = 0
this is the normalized fitness of IJCB eqs. 14-15 over N types. FE_k,t is the squared error of type
k's forecast as it enters the model (7.3).

- **Inertia:** every quarter only the fraction 1 - delta of the agents reconsiders its type. A small
  share therefore grows slowly even when the type forecasts well.
- **Score:** with `switching.performance = 'score'`, -FE_k,t becomes 100/(1 + abs(error)), the points
  that participants earn in the laboratory experiments (Assenza, Heemeijer, Hommes and Massaro 2021).
  A group with several variables adds up their scores.
- `shares.init`: initial shares, summing to 1 per group; `[]` = `shares.init_n2` for the default
  pair, equal shares otherwise. The initial fitness returns these shares through the logit. A type
  with initial share 0 stays out as long as `switching.memory` is above 0: its fitness is minus
  infinity and its share remains 0.
- `shares.fixed`: mode `'fixed_shares'`; not together with `shares.fixed_n2`.

With two types, RE first, and no inertia the engine calls the two-type
`hetlearn.switching.discrete_choice`; otherwise it calls `discrete_choice_n`; `init_fitness_n` gives
the initial fitness.

**Intensity and units.** A published intensity beta of the unnormalized Brock-Hommes form
(U = omega*U - FE) corresponds to chi = beta/(1 - omega) here. The units must match too: SW07's
squared errors are in percent per quarter. With squared errors another unit only rescales the
intensity (4.5). With the score no intensity undoes a change of units, so a published intensity
belongs to the score and to the unit of its errors. Assenza et al. measure errors in annualized
percent and use an intensity of 0.4. With squared errors in percent per quarter an intensity of this
size hardly moves the shares.

**Bayesian model averaging (`switching.rule = 'bayes'`).** The types of a share group are treated as
statistical models of the group's variables. Their shares are the posterior probabilities of these
models (Evans, Honkapohja, Sargent and Williams 2013). With l = `switching.bayes.forgetting`:

    w_k,t|t    proportional to  w_k,t|t-1 * p_k(e_k,t)
    w_k,t+1|t  proportional to  (w_k,t|t)^l
    S_k,t+1 = l*(S_k,t + e_k,t*e_k,t'),   m_{t+1} = l*(m_t + 1)

w_k,t+1|t is the share of type k in the next quarter, and e_k,t the vector of its forecast errors. p_k
is the density of a Student t distribution with m_t degrees of freedom and scale matrix S_k,t/m_t,
which the type's own past errors determine.

- Start: the weights are `shares.init` (or `shares.init_n2`), m is `switching.bayes.prior_obs`, and
  S is m times the covariance matrix of the errors of RE forecasts, the same for every type. If that
  matrix is singular the run stops (`hetlearn:switching:bayesStart`); `shares.structure =
  'per_variable'` gives every variable its own weights and avoids this.
- `forgetting = 1` is Bayes' rule. In a long sample the weight of the best type then goes to one and
  stays there. When forecasts feed back strongly into outcomes, the winner can depend on the path.
  Below 1, an error that is j quarters old counts with weight l^j, and the weights keep moving
  (dynamic model averaging, Raftery, Kárný and Ettler 2010).
- With information up to t-1 the forecasts look two quarters ahead, so consecutive errors overlap and
  the product of the densities is not an exact likelihood.
- The weights enter the model with `expectations.mode = 'switching'` only. Any types can be averaged,
  e.g. AR(1) and AR(2) learners side by side (field `plm`).
- `U_<type>` holds the log weights.

### 7.3 Forecast transforms: `expectations.transforms`

A transform changes the expectation as it enters the model; the type forecasts `<x>_exp1_<k>`
stay as formed. Fitness, `FE_<k>` and `f_<k>` use the transformed forecast; `fb_<k>` records the
forecast before the transforms. The kinds, their values and the fields `types`, `scope` and
`exclude` are on the website's page.

- The values are model parameters, so one generated file covers every value of a transform.
- Several transforms on one expectation apply in list order. Only one-step expectations are
  transformed.
- An equation-specific scope `'x@<label>'` names the equation by its exact label in the model
  file (SW07: `'Phillips curve, price setting'`, `'Wage Phillips curve, wage setting'`,
  `'Consumption Euler equation'`, `'Arbitrage equation for the value of capital'`).
- Anchored RE agents take their coefficients from the variant's own RE limit, so they know the
  transforms on the other expectations.
- A diagnostic transform must come first on its expectation, and it acts on RE types and on the
  model-consistent expectations only: on a learned or rule type of a learning variable the run
  stops. On the anchored RE(t-1) type its reference is the anchored E_{t-2} forecast
  `<x>_DEg_RE`, with memory states such as `c_REt2` in the anchor economy (variant 10,
  `test_anchor` A5). With period-t RE information that anchored reference is not built, so the
  run needs `expectations.re_info = 'lagged'` or `re_variant = 'model_consistent'`.

### 7.4 Learning rules

Learning types update with `beliefs.update` (`'rls'`, `'sac'`, `'kf'`, `'social'` or `'fixed'`, 4.3) and the
gain rules of 4.4. Five of the thirteen rules change only the PLM and these options: a mean-only PLM,
`beliefs.plm.by_var.pinf = struct('regressors', {{}}, 'constant', true)`, whose forecast is the
learned mean (adaptive expectations by exponential smoothing, variant 24); a constant gain of
0.018 in place of the endogenous gain (variant 26); sample autocorrelation learning,
`beliefs.update = 'sac'` (variant 20); an AR(2) PLM updated with the Kalman filter,
`beliefs.plm.default = 'ar2'` and `beliefs.update = 'kf'` (variant 25); and social learning,
`beliefs.update = 'social'` (variant 28). They need no agent types. With
the fields `plm`, `update` and `gain` of 7.1, learners with different PLMs and recursions can live
side by side.

### 7.5 The intercept-only type and the generalized anchor

A `'re_mean'` type forecasts the RE type's forecast plus a learned mean of its own error,
abar: target `<x>_feRE = x - <x>_exp1_RE{-1}`, a mean-only PLM (`alpha_<x>_feRE__<k>`) updated
with `beliefs.update` and `gain`, or the type's own. This is intercept-only learning with RE slopes
(variant 23). The type takes the RE type's variant and information. With abar held at 0 it forecasts exactly
as the RE type (`test_anchor` A6).

With social learning the agents copy each other's abar. In Grimaud, Salle and Vermandel (2025) the agents
know everything about the economy except the long-run values of the variables that they forecast. In the
toolbox this is a population with one type of this kind:

```matlab
cfg = a1_learn();
cfg.id = 'a1_social_long_run';
cfg.expectations.mode = 'learning';            % every agent learns
cfg.expectations.re_info = 'current';          % RE forecasts with the data of the quarter
cfg.expectations.types = {struct('name', 'SL', 'kind', 're_mean', 'update', 'social')};
cfg.beliefs.social.agents = 300;
res = hetlearn.run(cfg, 'save', false);
```

With anchored RE forecasts (`expectations.re_variant = 'anchored'`, the default) and given beliefs the
model has the solution of the paper (`test_social` S15). The agents of the paper copy a belief about the
long-run value of a variable, those of the toolbox a belief about the mean error of its RE forecast. With one
forward-looking variable the two are the same if the news is larger by the factor 1 + D, D being the effect of
the average belief on the variable (S16). With several variables the results are close, not identical (S17).

`hetlearn.anchor_coefficients(m, targets, states, 'lag', j, 'horizon', h, ...)` gives the
coefficients of E_{t-j} z_{t+h} in any solved economy, with chain states (own lagged forecasts)
solved out; `hetlearn.re_anchor_coefficients` is a wrapper of it with unchanged outputs. The
anchored RE agents of an economy with diagnostic memory states (variant 10) take their
coefficients from it.

### 7.6 The Kalman history: `history.mode = 'kalman'`

A time-varying Kalman filter of the model in force each quarter
(`hetlearn.engine.kalman_history`). In quarter t the ALM with the beliefs and shares from the end
of t-1 is solved, the filter predicts and updates with that quarter's data (quarters without
data are predictions only), and the agents learn from the filtered values in real time. Before
`beliefs.init.date` the ALM is the variant's RE limit.

- `history.mode = 'kalman'` needs `history.learn = true` and `history.re_states = 'smoothed'`.
  The project baseline sets `'filtered'`, which applies to the RE smoother only, so Kalman
  scenarios set `'smoothed'` again.
- `history.kalman.init`: `'stochastic'` starts from the asymptotic distribution of the first
  quarter's ALM (as IRIS `filter` does); `'smoothed'` starts at `beliefs.init.date` from the
  RE-smoothed state with P = 0.

Agents' information: forecasts made in t with data to t-1 (the RE(t-1) type) are the
predictions x_{t|t-1}; forecasts with period-t data use x_{t|t}; realized values and PLM
regressors are the filtered values stored when each quarter was filtered, not revised later.
With N types every type's forecast comes from these data; the target of a `'re_mean'` type is
rebuilt from x_{t|t} and the RE forecast the agents used. The forecast stage starts from the
filtered state at the origin.

Outputs: `res.kalman` (one-step predictions, errors, F_t, l_t, log likelihood, filtered and
predicted databanks, a and P at the origin), `kalman_errors.csv` in the results folder, and the
RMSE table by subsample:

```matlab
c = br19_target_believers();
c.history.mode = 'kalman';
c.history.re_states = 'smoothed';
c.forecast.origin = qq(2026, 2);
c.forecast.horizon = 4;
c.compare_with = {};
res = hetlearn.run(c, 'save', false);
T = hetlearn.engine.kalman_history('rmse', res);    % T.table: RMSE by observable and subsample
```

`res.kalman.ftypes_model_maxdiff` compares each type's forecast with the model's prediction of
`<x>_exp1_<k>`. It is rounding for a forecast that uses data of one date only: AR(1) and
mean-only PLMs, `'re_mean'` types, rules such as `x{-1}` or `0`. A forecast that also uses an earlier
date (an AR(2) PLM, a rule in `x{-1} - x{-2}` or `self{-1}`) differs after quarters without data.
The filter revises the missing quarter when later data arrive, and the agents keep the value they
saw. In the SW07 runs this is 2021Q1, the first quarter after 2020Q1-Q3 whose forecast uses them. The
adaptive rule of `br17_heuristics` remembers its forecast, so its difference fades out over the
quarters that follow; for the same reason it has a small one in the first quarters of learning, before which
the rule ran on the RE history. The prediction errors and the log likelihood are those of the model with the
beliefs and shares of the agents in either case.

### 7.7 The thirteen rules

Each row is a scenario file in `scenarios/sw07/br_portfolio/`: `cfg = a1_learn();` plus the
lines shown (abbreviated: `T(...)` = `struct(...)`, `FLEX = {'invef', 'pkf', 'rkf', 'cf',
'labf'}`). "Proposed" marks a value with no published counterpart. The last column is the caveat
to state with the results.

| Variant | Mechanism (source) | Lines on `a1_learn` | Values and their source | Caveat |
|---|---|---|---|---|
| `br01_level_k` | Level-k agents, levels 1 to 3 on a learned mean (Evans, Gibbs and McGough 2025) | five types: `T('name','RE','kind','re')`, `T('name','L0','kind','rule','rule','mean')`, `T('name','L1','kind','level','base','L0','k',1)`, and `L2`, `L3` with `k` 2 and 3 | equal initial shares, proposed; switching and the endogenous gain of the project baseline | the types switch by the discrete choice; the replicator dynamic of the paper is not in the toolbox |
| `br05b_cd_learn` | Cognitive discounting on the learning set (Gabaix 2020) | `T('kind','multiplier','types','all','value',0.94,'scope','learning','exclude',{FLEX})` | m = 0.94, Meggiorini and Milani (2021), US 1960-2007 | m comes from their model, not from SW07 |
| `br07_myopia_anchoring` | Myopia and anchoring (Angeletos and Huo 2021) | `T('kind','myopia_anchoring','types','all','value',[0.52 0.434],'scope',{{'pinf@Phillips curve, price setting'}})` | (omega_f, omega_b) = (0.52, 0.43), their Table 1; b = 0.43/0.99 | SW07 keeps its own indexation and habit, so the backward weight comes on top |
| `br10_diagnostic` | Diagnostic expectations, one-period memory (L'Huillier, Singh and Yoo 2024) | `T('kind','diagnostic','types',{{'RE'}},'value',0.44,'scope','all','exclude',{FLEX})` | theta = 0.44, their estimate in SW07 with Rotemberg pricing | no current-variable terms of L'Huillier, Singh and Yoo; the learners are not diagnostic |
| `br17_heuristics` | Four heuristics in place of RE agents and learners: adaptive expectations, weak and strong trend following, anchoring and adjustment (Anufriev and Hommes 2012; Assenza, Heemeijer, Hommes and Massaro 2021) | four types of kind `'rule'`: `ADA` `'0.65*x{-1} + 0.35*self{-1}'`, `WTR` `'x{-1} + 0.4*(x{-1} - x{-2})'`, `STR` `'x{-1} + 1.3*(x{-1} - x{-2})'`, `LAA` `'0.5*(mean + x{-1}) + (x{-1} - x{-2})'` with `'gain', T('rule','decreasing')`; `switching.performance = 'score'; switching.intensity = 0.4/(1 - 0.7); switching.memory = 0.7; switching.inertia = 0.9` | Assenza et al.: coefficients, intensity 0.4 on fitness that is not normalized, memory 0.7, inertia 0.9 | no RE agents; errors are in percent per quarter here and annualized in the experiments; strong trend following alone makes the economies of both papers unstable; estimates of the intensity are imprecise (Kukacka and Sacht 2023) |
| `br19_target_believers` | Target believers (Hommes and Lustenhouwer 2019) | three types, the third `T('name','TB','kind','rule','rule','0')`; `shares.init` a third each | shares 1/3 each, proposed; switching as in the project baseline | the three types nest the baseline pair; Hommes and Lustenhouwer use target believers and naive forecasters |
| `br20_sample_autocorrelation` | Sample autocorrelation learning (Hommes and Zhu 2014; Hommes, Mavromatis, Özden and Zhu 2023) | `beliefs.update = 'sac'` | the endogenous gain of the project baseline, from 0.05 | there can be several learning equilibria, so the start of learning matters |
| `br23_intercept_only` | Intercept-only learning (Gáti 2023; Carvalho, Eusepi, Moench and Preston 2023) | `types = {T('name','RE','kind','re'), T('name','IO','kind','re_mean')}` | the endogenous gain of the project baseline, from 0.05 | Gáti's anchoring function is left out, so the paths stay close to RE |
| `br24_mean_only` | Mean-only learning, adaptive expectations | `beliefs.plm.by_var.pinf = struct('regressors', {{}}, 'constant', true)` | the endogenous gain of the project baseline | none |
| `br25_kalman_filter` | AR(2) learners who update with the Kalman filter (Slobodyan and Wouters 2012) | `beliefs.plm.default = 'ar2'; beliefs.update = 'kf'` | the defaults of `beliefs.kf`: 0.97, 0.003 and 0.03, from Slobodyan and Wouters | the coefficients are pulled back to the initial beliefs throughout the sample |
| `br26_experience` | Experience-based learning, aggregate (Malmendier and Nagel 2016; Nagel and Xu 2022) | `gain.rule = 'constant'; gain.value = 0.018` | 0.018 per quarter (Nagel and Xu; Malmendier and Nagel's 0.0175) | no cohorts: a constant gain of 0.018 at Malmendier and Nagel's value |
| `br27_model_averaging` | Bayesian averaging of the RE and the AR(1) forecast (Evans, Honkapohja, Sargent and Williams 2013) | `switching.rule = 'bayes'; projection.facility = 'plm_alm'` | initial weights one half; no forgetting; 10 quarters for the initial variance, proposed | the weight of the AR(1) forecast goes to one in the history, so the learners alone drive inflation; under the facility `'alm'` their PLM may become explosive and inflation climbs far above the data before it returns |
| `br28_social_learning` | Social learning with an AR(1) (Arifovic, Bullard and Kostyshyna 2013; Grimaud, Salle and Vermandel 2025) | `beliefs.update = 'social'` | the defaults of `beliefs.social`: 0.3, 0.3 and 0.8, the numbers of Grimaud, Salle and Vermandel, with the size in standard deviations of the forecast errors and very many agents | beliefs move by a limited step a quarter, so the surge of 2021-22 is not fully in them at the peak; the agents learn both coefficients of the AR(1), those of Grimaud, Salle and Vermandel only long-run values |

The two references are `a1_re` (RE(t-1), the RE limit of the baseline) and `a1_learn`. All
thirteen variants learn on `{pinf}` as the baseline does, so `a1_re` is the RE reference of each.

### 7.8 Which stages take N types and transforms

| Stage | Status |
|---|---|
| History, `history.mode = 're_smoother'` | supported |
| History, `history.mode = 'kalman'` | supported; the thirteen rules run through it |
| History, `history.mode = 'inversion'` | not supported: `hetlearn:options:unsupported` |
| Forecast and scenario stage | supported |
| Density forecasts (`density.enabled`) | supported on the general path (a draw re-runs the forecast stage); the fast path stays two-type. Summarized: `n_model_<k>_<x>` per type and the beliefs of each learning type (`alpha_pinf__BR`, ...) |
| `hetlearn.evaluate` | supported; a variant with N types or transforms gets the RE filter of its own RE limit |
| `hetlearn.decompose` | supported; a result of `history.mode = 'kalman'` stops with `hetlearn:options:unsupported` |
| Ramsey policy (`policy.mode = 'ramsey'`) | not supported: `hetlearn:options:unsupported` |

"N types" here means any run on the N-type path: `expectations.types`,
`expectations.transforms`, `shares.init`, `shares.fixed`, `switching.inertia`,
`switching.performance = 'score'` or `switching.rule = 'bayes'`. The refusals name the options that
put the run there. `beliefs.update = 'sac'`, `'kf'` and `'social'` are not among them: with the two default types
they work with every stage, Ramsey policy and the inversion included. `hetlearn.estimate` takes all
of these options (8.3).

### 7.9 Outputs of N-type runs

| Output | Content |
|---|---|
| `res.learning.<x>` | per type k: `n_<k>` (discrete-choice share at the end of t; 0 outside the population), `n_model_<k>` (share in the model in t), `U_<k>` (fitness; the log weights with `'bayes'`), `FE_<k>` (squared error), `f_<k>` (forecast as it enters the aggregate), `fb_<k>` (before the transforms, only with transforms); `.types` |
| `res.learning.<target>__<k>` | belief series of each learning type (`alpha_pinf__BR`, `alpha_pinf_feRE__IO`, `alpha_pinf__LAA` for the term `mean`, `R_...`, `gain`, the gain rule's series); a level type has none, its coefficients follow from the beliefs of its level 0 |
| `res.paths.<x>_exp1_<k>` | the type's forecasts over the record dates (as `<x>_exp1_BR` in two-type runs) |
| `res.meta.types`, `res.meta.model_values` | the resolved types; the transform values (with transforms only) |
| events | the types of 5.2; level-k types add `projection_level` |

`learning.csv` carries the same series in long form.


---

## 8. Estimation

`hetlearn.estimate(cfg)` estimates parameters of a scenario by Bayesian methods: the posterior
mode, the Hessian there, Metropolis-Hastings chains and the marginal likelihood. The parameters
can be those of the model, the standard deviations of its shocks, and options that hold a number,
such as the gain or the intensity of the switching. The scenario is an ordinary one plus the
option block `estimation`; the model, the parameters that are not estimated and the expectations
are read as in `hetlearn.run`. The website's Estimation page goes through an example and the
technical appendix has the equations. This section gives the options and their checks, what the
likelihood contains, how each step is computed, and the outputs.

```matlab
cfg = i1_learn();                                       % any scenario
cfg.id = 'my_estimation';
cfg.estimation.sample = [qq(1957, 1), qq(2019, 4)];
cfg.estimation.presample = 12;
%    name          prior        mean    sd      lower  upper
cfg.estimation.params = {
    'kappa',       'beta',      0.05,   0.025,  [],    []
    'std_eps_r',   'inv_gamma', 0.1,    2,      [],    []
    'gain.value',  'gamma',     0.035,  0.015,  0,     1};
cfg.estimation.sampler.draws = 10000;                   % 0 (the default): mode and Hessian only
est = hetlearn.estimate(cfg);                           % writes results/my_estimation/

c = hetlearn.at_estimates(i1_learn(), est);             % a scenario at the posterior mode
res = hetlearn.run(c, 'save', false);
```

### 8.1 The option block `estimation`

| Option | Default | Meaning |
|---|---|---|
| `estimation.params` | `{}` | One row per parameter (8.2); required |
| `estimation.database` | `''` | Data file in the package folder; `''` = `spec.database` |
| `estimation.sample` | `[]` | First and last quarter that the filter reads; `[]` = `spec.filter_range`, from `history.start` on if that is set |
| `estimation.presample` | 4 | Quarters at the start of the sample that the filter reads and the likelihood leaves out; learning starts after them |
| `estimation.mode.starts` | 1 | Searches for the mode: the first from the start values, the others from prior draws |
| `estimation.mode.max_iter` | 300 | Iterations of one search |
| `estimation.mode.tol` | 1e-5 | A search ends when it improves the log posterior by less |
| `estimation.mode.seed` | 0 | Random numbers of the prior draws |
| `estimation.sampler.draws` | 0 | Draws per chain, the burn-in included; 0 = mode and Hessian only |
| `estimation.sampler.chains` | 4 | Number of chains |
| `estimation.sampler.burn` | 0.5 | Share of the draws discarded |
| `estimation.sampler.acceptance` | 0.33 | Acceptance rate that the scale of the proposals is set for |
| `estimation.sampler.seed` | 0 | Random numbers of the chains |

`hetlearn.run` reads nothing in this block, so an estimation scenario with a forecast origin also
runs as an ordinary one.

### 8.2 Parameters and priors: `estimation.params`

One row per parameter: `{name, prior, p1, p2, lower, upper, start}`. The last three may be `[]` or
left out.

- **`name`**: a parameter of the package's parameter function, `std_<shock>`, or the path of a
  number in `gain`, `switching` (with `switching.bayes`), `shares`, `beliefs.kf`, `beliefs.social` or
  `expectations.transforms`, e.g. `'gain.by_var.pinf'`, `'beliefs.kf.rho'`, `'beliefs.social.size'` or
  `'expectations.transforms(1).value'`. The scenario has to hold a number there. In `beliefs.social` these are
  `size`, `by_var.<x>`, `memory` and `probability`; with `agents = Inf` only probability*size^2 matters, so
  one of `probability` and `size` stays fixed. The fields of a
  single type (7.1) cannot be estimated. Beliefs,
  shares and the other parameters that the toolbox adds to the model file follow from the run and
  cannot be estimated. With `expectations.mode = 'rational'` a learning option has no effect and
  is refused.
- **`lower`, `upper`**: bounds of the search and of the draws, on top of the support of the prior.
  The prior is divided by its mass between the bounds, so it stays a proper density and marginal
  likelihoods stay comparable. The bounds of an option have to lie inside the values that
  `hetlearn.load_options` accepts (the gain: 0 to 1).
- **`start`**: where the first search begins; `[]` = the value of the scenario, or the prior mean
  when that value is outside the bounds.

| `prior` | `p1`, `p2` | Support |
|---|---|---|
| `'normal'` | mean, standard deviation | all values |
| `'gamma'` | mean, standard deviation | above 0 |
| `'beta'` | mean, standard deviation | between 0 and 1 |
| `'inv_gamma'` | mean, standard deviation (may be `Inf`) | above 0; Dynare's `inv_gamma_pdf` |
| `'inv_gamma_scale'` | scale s, degrees of freedom | above 0; the form of An and Schorfheide (2007) |
| `'uniform'` | lower end, upper end (Dynare's `uniform_pdf` takes mean and standard deviation) | the interval |

A single parameter that is not estimated can be changed without a new parameter file:
`cfg.param_values.kappa = 0.05` replaces the value of the parameter function in every function
that loads the model.

### 8.3 What the likelihood contains

The likelihood is the one of the Kalman history (7.6), whatever `history.mode` the scenario has:
the density of the one-step prediction errors of the law of motion in force in each quarter. The
beliefs and shares in it were formed from data up to the quarter before, so they are known when
the quarter's data arrive and the Kalman filter applies. Under rational expectations it is the
usual filter with constant coefficients.

- **Sample.** The filter starts from the asymptotic distribution of the rational-expectations
  model. Learning starts in the first quarter of the likelihood, from the initial beliefs of
  `beliefs.init.method` at the parameter values being evaluated; `beliefs.init.date` must be
  empty or that quarter. Missing values are allowed in any observable and quarter except that the first and the
  last quarter of the sample need at least one value.
- **No likelihood.** Values without a unique stable solution, and values at which the projection
  facility finds no stable law of motion from the first quarter on, have log posterior `-Inf`; so do
  values at which an economy of a level-k type has no stable solution with the initial beliefs. The
  second output argument of `hetlearn.estimation.likelihood` says why.
- **Jumps.** When the facility acts in a quarter, the beliefs go back one step. Whether it acts
  depends on the parameters, so the likelihood jumps wherever the set of these quarters changes.
  Search and Hessian take this into account (8.4).
- **Social learning** needs `beliefs.social.agents = Inf`, the default. With simulated agents other agents win
  the comparisons when a parameter changes a little, so the likelihood jumps everywhere, and the search and
  the Hessian are not reliable (warning `hetlearn:estimate:agents`).
- **Against `hetlearn.run`.** A run with `history.mode = 'kalman'` at the estimates and on the same
  data file gives the same log likelihood in every quarter of the sample: `hetlearn.at_estimates` lets
  its filter and its learning start where those of the estimation did (8.6).
- **Initial beliefs.** `'re_moments'` and `'equilibrium'` are computed again for every parameter
  value; `'presample'` runs its regressions on the filtered values of the presample, which has to be
  longer than the number of coefficients, and should be much longer.
- **Not supported:** nonlinear models, Ramsey policy, `beliefs.init.method = 'training_ols'`,
  `history.kalman.init = 'smoothed'`, `history.learn = false`.

An evaluation solves the model once per quarter when agents learn, and once more for every level of
level-k types. `hetlearn.engine.fast_solver` does this without IRIS, to rounding error, for models it
can take apart; otherwise the output of `hetlearn.estimate` says that IRIS solves every quarter, and the
estimation is slower by an order of magnitude. With an estimated forecast transform the solver is
prepared anew for every parameter vector, which takes longer than with fixed transforms. Whether a
model has a stable solution is always decided by IRIS.

### 8.4 How each step is computed

- **Mode** (`hetlearn.estimation.maximize`). A quasi-Newton search in unbounded coordinates.
  Steps that end at a jump continue along it, and before a search ends it compares the point with
  its neighbors on both sides of every parameter. `est.mode.searches` has one row per search. When
  searches end at different values the posterior has several maxima, and `mode.starts` should be
  larger.
- **Hessian** (`hetlearn.estimation.hessian`). Finite differences with steps of a tenth of the
  conditional standard deviation. A mode at a bound has a slope there and no curvature; its
  parameter is left out of the covariance matrix. With learning the mode often lies next to a
  jump: the density falls smoothly on one side and drops on the other. The differences are then
  taken beside the mode, on the smooth side, with smaller steps. In both cases there is no Laplace
  approximation, because the density around the mode is not close to normal; the chains and their
  marginal likelihood are not affected. A Hessian that is not positive definite is reported as it
  is: there is no Laplace approximation either, and asking for chains is an error. The message
  names the combination of parameters along which the density does not fall.
- **Chains** (`hetlearn.estimation.metropolis`). Random-walk proposals with the covariance of the
  Hessian, from points spread around the mode. Scale and covariance adapt during the burn-in only.
  `est.params.rhat` and `est.params.ess` are the convergence statistics of Vehtari et al. (2021).
  Split R-hat is the larger of the values for the draws and for their distances from the median, so
  it finds chains with different centers and chains with different spreads. Values above about 1.01
  to 1.05 mean that the chains are too short. The effective number of draws is the one for the center
  of the distribution. A draw with a higher log posterior than the mode gives the warning
  `hetlearn:estimate:higher_draw`, and `est.chains.highest.x` is then the place to search from.
- **Marginal likelihood** (`hetlearn.estimation.marginal_likelihood`). The Laplace approximation
  at the mode and, with chains, Geweke's modified harmonic mean over nine shares of the draws;
  `est.marginal.by_share` should vary by a few tenths at most.

### 8.5 Pieces and parallel sessions

Every piece of the work is written to `results/<id>/estimation/` with a hash of the model file,
the data, the options and the priors. A call that was interrupted goes on where it stopped, a
second call reads what is finished, and a change of any of these starts the work again. A finished
search goes on when `mode.tol` is made smaller, or `mode.max_iter` larger if that had stopped it.
`'redo', true` starts again in any case, together with `'part'` only that piece. The pieces can run in
separate MATLAB sessions:

```matlab
hetlearn.estimate(cfg, 'part', 'search', 'number', k)     % k = 1 .. estimation.mode.starts
hetlearn.estimate(cfg, 'part', 'hessian')                 % when every search has ended
hetlearn.estimate(cfg, 'part', 'chain', 'number', k)      % k = 1 .. estimation.sampler.chains
est = hetlearn.estimate(cfg);                             % collects the pieces
```

Random numbers come from separate streams by chain, so the draws are the same in one session or
in several. `hetlearn.estimate` computes on one thread: the matrices are small, and with a model of
the size of SW07 two threads per session took three to four times as long on a busy computer. More
processor cores are used by more sessions.

### 8.6 After the estimation

- `hetlearn.at_estimates(cfg, est)` returns a scenario with the estimated values: model parameters
  in `cfg.param_values`, options at their place. Where the scenario leaves `history.start` and
  `beliefs.init.date` empty, they become the first quarter of the estimation's sample and of its
  likelihood, so a run with `history.mode = 'kalman'` has the states, beliefs and shares of the
  estimation. This does not hold after an estimation with a data file of its own
  (`estimation.database`), because `hetlearn.run` reads the file of the package; a warning says so.
  `est` is the output of
  `hetlearn.estimate`, the id of a saved estimation, or an `estimates.csv` (its path, or its path in
  the package folder, as in `'estimates/est_ijcb3_re.csv'`); `'at', 'mean'` takes the posterior means.
  The scenario has to have the model and the other parameters of the estimation. A csv file records
  neither these nor the sample, so a scenario that reads one should start from the estimation scenario.
- `hetlearn.compare_estimates({'id1', 'id2'})` compares marginal likelihoods. It stops when the
  data, the quarters or the presample differ.
- `hetlearn.plot_estimates(est)` draws the prior and the posterior density of each parameter.

| File in `results/<id>/` | Content |
|---|---|
| `estimation.mat` | `est`, all of the results (`help hetlearn.estimate` lists the fields) |
| `estimates.csv` | one row per parameter: prior with its mean and 90 percent interval inside the bounds, bounds, start, mode, standard deviation at the mode and, with chains, mean, median, standard deviation, 5th and 95th percentile, R-hat, effective number of draws |
| `estimation_loglik.csv` | by quarter at the mode: log density, number of observations, prediction errors |
| `estimation_densities.csv` | prior and posterior densities on a grid, for figures |
| `estimation.txt` | the summary that the function prints |
| `estimation/` | the pieces (8.5) |

### 8.7 The estimations in the repository

| Scenario | What it estimates | Size |
|---|---|---|
| `est_as07_re` | The An and Schorfheide (2007) model with the data and priors of Herbst and Schorfheide (2016), rational expectations: a check against published results | 13 parameters, 80 quarters |
| `est_ijcb3_re` | The three-equation model with rational expectations | 13 parameters, 240 quarters |
| `est_ijcb3_learners` | The same, every agent learns about inflation | 14 parameters |
| `est_ijcb3_learn` | The same with switching between rational agents and learners | 16 parameters |

The files are in `scenarios/as07/estimation/` and `scenarios/ijcb3/estimation/`. The three-equation
estimations have the same data, priors and fixed parameters, so their marginal likelihoods can be
compared. The trends of inflation and the interest rate are set to the sample means through
`param_values`; `est_ijcb3_re.m` says why. The results are on the website (Application 8 and the
Estimation page), and the estimates are in `models/<name>/estimates/<scenario>.csv`.

`i1_re_estimated`, `i1_learners_estimated` and `i1_learn_estimated` in the same folder run the
forecast from the 2022Q2 peak at these estimates, with `history.mode = 'kalman'`, so that history
and forecast are those of the estimated model.

Run times on a laptop, added up over all pieces: `est_as07_re` 15 minutes, `est_ijcb3_re` half an
hour, `est_ijcb3_learners` about 6 hours and `est_ijcb3_learn` about 19 hours, because its chains are
the longest. With four sessions side by side (8.5) the last two take about 2 and 5 hours. The forecasts
take a few seconds each.

### 8.8 Errors and warnings

| Identifier | Cause |
|---|---|
| `hetlearn:estimation:params` | A row of `estimation.params`: unknown name, invalid prior, bounds without values, an option without a number |
| `hetlearn:estimation:problem` | The scenario or the sample cannot be estimated (8.3) |
| `hetlearn:estimate` | A step cannot be done: no likelihood at the start values, a piece that is missing, chains with a Hessian that is not positive definite |
| `hetlearn:load_model:params` | A name in `param_values` that is not a parameter of the model |
| `hetlearn:at_estimates:other`, `:mean`, `:none`, `:at` | Another model or other fixed parameters than in the estimation; no posterior means; no saved estimation; `'at'` is neither `'mode'` nor `'mean'` |
| `hetlearn:at_estimates:database` (a warning) | The estimation read another data file than `hetlearn.run` does, so the run has another history (8.6) |
| `hetlearn:compare_estimates:data`, `:none` | Estimations on different data; no saved estimation |
| `hetlearn:estimate:agents` (a warning) | Social learning with a finite number of agents (8.3) |
| `hetlearn:estimate:flat` (a warning) | The likelihood does not change with a parameter at the start values, so its posterior is the prior |
| `hetlearn:estimate:higher_draw` (a warning) | A draw of the chains lies above the mode (8.4) |
