# HetLearn: design specification

This file specifies how the code is built (package contract, generator, timing, engine stages,
option tree, outputs, tests and their tolerances); the methods document, with the equations in
their own notation, is the technical appendix in `docs/technical_appendix/`.

HetLearn is a MATLAB wrapper around the IRIS toolbox (tested on IRIS 20230622,
MATLAB R2025a). It takes a self-contained IRIS model (model file, parameterization,
optional steady-state solver) and an IRIS-readable database, and runs forecasts and
scenarios in which expectations are a time-varying mix of rational expectations (RE)
and adaptive learning (bounded rationality, BR). The switching follows Özden (2025),
"Heterogeneous Expectations and the Business Cycle", International Journal of Central
Banking (IJCB) 21(1), eqs. (12)-(16) and Appendix D. The parameters of a scenario can be
estimated by Bayesian methods (sec. 20).

This file is the contract for the code. Every user-facing option, with its checks, is
described in `docs/USER_GUIDE.md`; the option table is on the website's Options reference
(`docs_site/reference/options.md`).

---------------------------------------------------------------------------------------

## 1. Folder layout

```
iris_toolbox_learning/
  setup_paths.m              adds IRIS + toolbox/ to the path, runs iris.startup
  run_applications.m         runs the application groups, decompositions and evaluation parts
  config/master_options.m    project-wide option overrides (edited by hand)
  toolbox/+hetlearn/         the toolbox source (not edited for a scenario or model change)
  models/<name>/             one self-contained folder per model (sec. 2)
  scenarios/<name>/*.m       one file per scenario (sec. 6); scenarios/<name>/estimation/ those that estimate (sec. 20)
  results/<scenario_id>/     outputs of each scenario run (sec. 9)
  tests/                     unit tests (toy New Keynesian model) and model validation tests
  docs/                      USER_GUIDE.md, DESIGN.md (this file), technical_appendix/
  docs_site/                 the website (MkDocs sources)
```

## 2. Model package contract

A model folder `models/<name>/` must contain `model_spec.m`, a function with no inputs
returning a struct:

| field | meaning |
|---|---|
| `name` | model name, e.g. `'sw07'` |
| `model_file` | IRIS model file, relative to the folder |
| `params` | function name (in the folder) returning a struct of parameter values, incl. `std_<shock>` |
| `sstate` | optional function handle name `m = f(m)`; empty for linear models |
| `linear` | true/false (passed to `Model.fromFile`) |
| `assign` | struct of the model file's own `!if` switches (may be empty) |
| `database` | IRIS-readable databank file (CSV written by `databank.toCSV`, or .mat) |
| `filter_range` | `[start, end]` dates for the RE filter |
| `observables` | cellstr of measurement variable names |
| `report` | struct: labels and transformations for reporting (sec. 10) |
| `policy` | optional (sec. 13): `instrument`, `rule_label` (exact label of the rule equation), `targets` (struct of expressions in model variables, lags `x{-k}` allowed), `discount` (expression, `$substitutions$` allowed, or a number). Without it there is no Ramsey mode and no loss accounting |

Everything the toolbox generates for a model goes into `models/<name>/generated/`.

## 3. Extended model generator: `hetlearn.extend_model`

```
meta = hetlearn.extend_model(spec, plmSpec)   % writes generated/<name>_ext_<plmtag>.model + _meta.mat
```

### 3.1 Lead detection
- Leads are detected only on declared **transition variables**, only inside
  `!transition_equations` (alias `!equations`) and `!substitutions` sections, and only in
  the dynamic part of an equation (text before `!!`).
- Comment text and quoted labels (`"..."`, `'...'`) are never modified. IRIS 20230622
  accepts only `%` and `%{ %}` comments, so `//` and `/* */` delimiters in a source file
  are converted to `%%` and `%{ %}` (text unchanged).
- Accepted lead notations (whitespace tolerant), all normalized to the IRIS form:
  `x{+k}`, `x{k}`, `x{t+k}`, `x[+k]` (IrisPie), `x(+k)` (Dynare), for integer k >= 1.
  Non-IRIS lag forms (`x[-k]`, `x{t-k}`, `x(-k)`) are normalized to `x{-k}`. IRIS cannot
  load the non-IRIS forms, so the collapse test (3.4) compares against
  `generated/<name>_norm.model`, the source with only its subscripts normalized.
- Pseudo-functions that create leads (`diff`, `difflog`, `mov*` with a lead or a forward
  window) are rejected with an error that names the equation; they must be rewritten by hand.
- Files using `!for` or `!import`/`!include` are expanded with the IRIS preparser first.
- The model's own `!if`/`!switch` blocks (switches from `spec.assign`) stay in the generated
  file, but forward-looking variables and max leads are detected on the branches that
  `spec.assign` selects (IRIS preparser). A variable whose leads sit
  only in inactive branches is not forward-looking and keeps `x{+k}` there. The cache key
  includes `spec.assign`.
- Name collisions with generated names are an error.

### 3.2 Rewriting
For each forward-looking variable `x` with maximum lead K:
1. Replace every `x{+k}` by `x_expk` (k = 1..K).
2. Append definitions (new sections appended at the end of the file; IRIS allows
   repeated sections, so the declaration blocks of the source are not touched):

```
!transition_variables
    "Aggregate expectation of x{+1}" x_exp1
    "Aggregate expectation of x{+k}" x_expk                 (k = 2..K)
    !if br_x
        "RE expectation of x{+1}" x_exp1_RE
        "BR (adaptive learning) expectation of x{+1}" x_exp1_BR
    !end
!parameters
    n1_x, n2_x, alpha_x, beta_x     (belief names depend on the PLM, sec. 4.2)
!transition_equations
    !if br_x
        x_exp1 = n1_x*x_exp1_RE + n2_x*x_exp1_BR;
        x_exp1_RE = x{+1};
        x_exp1_BR = <PLM forecast expression, sec. 4.2>;
    !else
        x_exp1 = x{+1};
    !end
    x_expk = x_exp(k-1){+1};          (k = 2..K)
```

Parameters are declared unconditionally (unused parameters are harmless); variables and
equations sit inside the `br_x` toggle. With `expectations.re_info = 'lagged'` the loader
uses a separate file with an E_{t-1} x_{t+1} block instead (`<name>_ext_<tag>_relag.model`,
sec. 19).

### 3.3 Model-file toggles
`br_<x>` (one per forward-looking variable) is an IRIS `!if` switch. The loader sets it
from the scenario's list of learning variables (`true` = this variable's expectation is
the RE/BR mix, `false` = pure RE, with no extra variables in the model). The model's own
`!if` switches are passed through from `spec.assign`.

### 3.4 Generator checks (run every time a file is generated)
- The extended model with every `br_x = true`, `n1_x = 1`, `n2_x = 0` must reproduce the
  original model: IRFs to every shock, all original variables, 40 periods, max abs
  difference < 1e-10. The same with every `br_x = false`.
- `meta` records: source file, source hash, PLM spec, forward variables, max leads,
  generated variable/parameter names, toggle names, timestamp.
- Regenerate only if the source hash or the PLM spec changed.

## 4. Expectations

### 4.1 Aggregate expectation
`x_exp1_t = n1_x * x_exp1_RE_t + n2_x * x_exp1_BR_t`, with `n1_x + n2_x = 1` enforced by
the toolbox (it always sets `n2_x = 1 - n1_x`). The shares used in period t are the shares
computed at the end of period t-1 (IJCB eq. 16, footnote 13).

RE agents: `cfg.expectations.re_variant` (sec. 11). The default is `'anchored'`: RE agents use the pure-RE model's forecast at the current
state. The alternative `'model_consistent'` is `x_exp1_RE = x{+1}`, the model-consistent
expectation in the heterogeneous economy, under anticipated utility (beliefs and shares
are treated as permanent when the model is solved; re-solved every quarter).

### 4.2 Perceived law of motion (PLM) and the BR forecast
Information assumption: in period t, BR agents observe data up to t-1. A PLM
equation for variable v is

    v_t = alpha_v + sum_j beta_{v,j} * u_j,{t-l_j} + error,    l_j >= 1

where the regressors `u_j{-l_j}` are lags of model variables. The 1-step-ahead BR forecast
of x_{t+1} is built by iterating the PLMs forward from the information set {.., t-1}:

    E(v, h) = alpha_v + sum_j beta_{v,j} * T(u_j, h - l_j)          (forecast of v_{t+h})
    T(u, k) = u{k}        if k <= -1      (observed)
            = E(u, k)     if k >= 0       (must itself be forecast)
    x_exp1_BR = E(x, 1)

For the default AR(1) PLM this gives

    x_exp1_BR = alpha_x + beta_x*(alpha_x + beta_x*x{-1});

Option `beliefs.info`: `'lagged'` (default)
is the information assumption above. `'current'` follows IJCB eq. (12): BR agents see
period-t data, `E_t x_{t+1} = alpha_{t-1} + beta_{t-1} x_t`, determined jointly with x_t,
and beliefs are updated after x_t is realized, so the forecast in t still uses phi_{t-1}.
The recursion is the same with T(u,k) = u{k} for k <= 0; since every lag is >= 1, E(x,1)
never recurses: AR(1) `alpha_x + beta_x*x`, AR(2) `alpha + b1*x + b2*x{-1}`, VAR
`alpha + B X_t`, derived and auxiliary regressors dated t. The generator writes both forms
inside each `br_x` block under the global toggle `!if br_info_current` (the loader sets it
from the option; generator version 4). RLS and switching are unchanged: FE_t compares x_t
with the forecast made in t-1 (under `'current'`, alpha_{t-2} + beta_{t-2} x_{t-1}), and
the RLS regressors are dated t-1 and earlier. The engine's per-period timing assert and the
history stage use the same information set (`sys.info`).

Any regressor variable that is not a learning variable gets an auxiliary PLM (default:
AR(1) with constant), estimated by the same RLS, so that the system is closed. The
generator writes E(x,1) as nested text.

Belief parameter names: AR(1) with constant on own lag only -> `alpha_x`, `beta_x`.
Any other PLM -> `alpha_x`, `beta_x__<u>_l<l>`. Constant optional (`constant=false` drops
`alpha_x`).

PLM spec format: `plm.default = 'ar1'`; `plm.by_var.<x> = struct('regressors',{{'x{-1}','x{-2}'}}, 'constant', true)`.
Shorthands: `'ar1'`, `'ar2'`, `'ar1_noconst'`.

### 4.3 Belief updating: constant-gain RLS (IJCB eq. 13)
For each PLM equation e with regressor vector z_{t-1} = [1; regressors dated <= t-1] and
target v_t, after v_t is realized:

    R_t   = R_{t-1} + g_t * (z_{t-1} z_{t-1}' - R_{t-1})
    phi_t = phi_{t-1} + g_t * R_t^{-1} z_{t-1} (v_t - phi_{t-1}' z_{t-1})

phi_t is used in period t+1. Equation by equation, each with its own R.
Gain `g_t` comes from a gain rule `hetlearn.gain.<rule>`: `'constant'` (`gain.value`,
`gain.by_var.<x>`), `'koz'`, the endogenous gain of sec. 18, or `'decreasing'`, 1/(t0 + k + 1) at
the k-th update with t0 = `gain.decreasing.t0`. The rule interface (calls
`'fields'`, `'init'`, `'gain'`, `'update'`, with the rule's state kept in the learning state)
is described in sec. 18.

Belief modes: `'rls'` (endogenous), `'fixed'` (held at their initial values), `'sac'` (the mean, the
variance and the first-order autocorrelation of the variable, with the same gain; AR(1) PLMs with a
constant), `'kf'` (Kalman filter on the coefficients, with its own gain) and `'social'` (agents with coefficients
of their own, who receive news and copy the better forecaster; no gain). Section 21 has the last three.

### 4.4 Projection facility
The projection facility is the only stabilizing device. The option names of earlier
devices (`projection.max_root`, `.method`, `.scope`, `.on_failure`, `switching.error_scale`,
`.error_scale_ref`) raise `hetlearn:options:removed`, which points to `projection.facility`. Terms:
PLM = the agents' forecasting rule; ALM = the model with the beliefs and shares plugged in.

`projection.facility` (`hetlearn.engine.facility`, called from `update_learning` and the
stages):
- `'none'`: no restriction. A model that cannot be solved in a period where it must be
  simulated stops the run: `hetlearn:engine:noSolution` with the date, the stage, the BR
  shares, the largest root of each PLM block, the beliefs and the IRIS stability flag. A
  linear model without leads (anchored RE, every forward-looking variable learning) has a
  solution for any beliefs and shares: the backward simulator runs it as is and logs an
  `explosive` event (sec. 11). A history stage that does not simulate the model (the
  RE-smoothed history) solves nothing.
- `'alm'` (restrict the ALM only): the PLMs are never touched; explosive PLMs are allowed
  while the ALM is stable. When the ALM is unstable (IRIS finds no unique stable solution;
  for a model without leads, a backward transition root with modulus above 1), every
  belief (phi and R of every PLM equation, auxiliary ones included) goes back to its value
  before this period's update (`S.prev`), the model is solved again, event
  `projection_alm`. No search for the forecast that causes the instability.
- `'plm_alm'` (default): first the PLM blocks, case by case, then the ALM check as under
  `'alm'`. A PLM block is a connected set of PLM equations (linked through their
  regressors; a VAR is one block; an auxiliary equation belongs to the block of the
  equations that use it; separate AR(1) PLMs are separate blocks; `hetlearn.plm.blocks`).
  A block whose candidate beliefs have a largest companion root above 1 in modulus
  (AR(1): |beta| > 1; non-finite candidates count as explosive) keeps its previous phi and
  R, event `projection_plm` with the block and its root; the other blocks update. Every
  candidate comes from phi_{t-1}, R_{t-1} and each block is judged on its own equations,
  so the outcome does not depend on the equation order.
- Under `'alm'` and `'plm_alm'`, a model still unstable with every belief at its previous
  value (the shares alone make it unstable) also keeps the previous quarter's model shares:
  the beliefs and model shares last in force,
  which solved, stay in the model for that quarter, event `projection_alm_shares` ("beliefs
  and model shares kept at the previous quarter's values"; `projection_alm` stays the
  beliefs-only step, and each check logs at most one of the two). Switching carries on:
  the fitness measures and the discrete-choice shares (`S.zetaRE`, `S.zetaBR`, `S.n1`,
  recorded `n1`/`n2`) keep updating from the forecast errors, and the next quarter tries
  the new shares again. The kept shares sit in `S.n1m_keep` for one quarter
  (`hetlearn.engine.shares_for_mode` returns them; `update_learning` clears them before the
  next check); `S.n1m_last` holds the model shares in force in the period being updated.
  Fixed-share modes never reach this step (their shares do not change).
- The run stops only when no earlier solved model exists: the initial beliefs and shares are
  already unstable at the first check of a run (the first history quarter, or the first
  forecast quarter with `history.learn = false`). Error `hetlearn:engine:almUnstable`: date,
  stage, shares, beliefs, IRIS flag, "no stable solution and no earlier solved model to
  fall back on". The same applies to a stage whose model differs from the one checked
  before (a Ramsey forecast model at the origin), when the previous quarter's beliefs and
  shares do not solve that model either.

Where the check runs. Beliefs formed at the end of t (phi_t, with the shares n_t) are in
force in t+1, so the ALM check solves the model of t+1 at the end of t, right after the
RLS and PLM step, and the solved model is reused when t+1 is simulated (no extra solve,
except one after the last forecast period). The same rules apply in every stage that
updates beliefs, with one or many learning variables: the RE-smoothed history (the model
is solved only for the check; the history model before the origin, the rule model of a
Ramsey scenario, and the forecast model at the origin), the inversion history, the
forecast, density draws, `hetlearn.evaluate` runs and the Ramsey continuation. The solve
is skipped when every BR model share is 0 (mode `'rational'`): the ALM is then the RE
model. A start-of-period solve that still fails (a model not checked at the end of the
previous period, e.g. `history.learn = false`) goes through the same rules; a revert there
rewrites the record of the previous period, and kept shares are the shares of that
period. `res.learning` therefore holds the beliefs actually in force (reverted ones
included) and `n1_model` the model shares in force (kept ones included) over the forecast
and the inversion, which `hetlearn.decompose` uses; `n1`/`n2` remain the discrete-choice
shares. Over the RE-smoothed history `n1_model` stays NaN (no model is simulated there);
the kept shares are carried in the state, so the next check and the forecast's first
period use them.

Gain processes (`gain.rule = 'koz'`) update from FE_t whatever the facility does (sec.
18); the facility never touches `S.gain`. Order in `update_learning`: errors from
phi_{t-1}; `rule('gain', ...)`; RLS candidates; PLM blocks; ALM check; `rule('update',
...)`.

Events (`res.events`, `events.csv`, with a `stage` column: history, inversion, forecast):
`projection_plm`, `projection_alm`, `projection_alm_shares`, `explosive`, `rls_missing` (missing data, that
equation keeps its beliefs), `shares_nan` (non-finite shares, previous fitness and shares
kept), `gain_bound` (sec. 18). `res.meta.history_alm_check_s`, `.history_alm_n_check`,
`.history_alm_n_solve` measure the history-stage check; `res.meta.forecast_n_solve` the
forecast solves. Tests: `tests/test_facility.m`.

### 4.5 Switching (IJCB eqs. 14-15)
Forecast errors are 1-step-ahead errors of the forecasts made in t-1 (both types):

    FE^RE_t = sum_{v in G} (v_t - x_exp1_RE_{v,t-1})^2
    FE^BR_t = sum_{v in G} (v_t - x_exp1_BR_{v,t-1})^2
    zeta^i_t = -(1 - omega) FE^i_t + omega zeta^i_{t-1}
    n1_t = exp(chi zeta^RE_t) / (exp(chi zeta^RE_t) + exp(chi zeta^BR_t)),   n2_t = 1 - n1_t

G is the share group: `shares.structure = 'per_variable'` -> one group per learning
variable, G = {x}; `'universal'` -> one group for all learning variables, G =
`shares.master` (one variable name; a cellstr sums the squared errors, as the IJCB paper
does for inflation and the output gap). Computed in a numerically stable form. The
squared errors enter unscaled. chi = 0.51 by default, IJCB's estimate on quarterly data,
the units of SW07.
Initial fitness: zeta^RE_0 = 0 and zeta^BR_0 set so that n2_0 = `shares.init_n2`.

### 4.6 Expectation modes (`cfg.expectations.mode`)
| mode | n2 for learning variables | shares updated | beliefs updated |
|---|---|---|---|
| `'rational'` | 0 | no (fitness tracked as a diagnostic) | per `beliefs.update` (diagnostic only) |
| `'learning'` | 1 | no | per `beliefs.update` |
| `'fixed_shares'` | `shares.fixed_n2` (scalar or per variable) | no | per `beliefs.update` |
| `'switching'` | endogenous, sec. 4.5 | yes | per `beliefs.update` |

Variables not in `cfg.expectations.variables` are pure RE (`br_x = false`). `'all'` selects
every forward-looking variable. In `'rational'` mode the learning variables keep their
`br_x = true` blocks with n1 = 1, so the RE scenario has the same model structure as the
learning scenarios it is compared with (the collapse test in 3.4 makes this exact RE).

### 4.7 Belief initialization (`cfg.beliefs.init`)
- `method = 're_moments'` (default, as in IJCB sec. 3.1): phi_0 = E[z z']^{-1} E[z v] and
  R_0 = E[z z'], from the unconditional moments of the RE model (`acf`, with the steady
  state supplying the means).
- `method = 'equilibrium'` (`hetlearn.init.equilibrium`): phi_0 = T(phi_0) at the initial shares.
  T(phi) = the projection coefficients (as in `re_moments`) at the moments of the model solved with
  beliefs phi and shares `init_n2`, both constant: a behavioral learning equilibrium (Hommes and
  Zhu 2014); R_0 from the same moments. Iteration from the RE moments: phi moves by a step times
  T(phi) - phi; the step is halved when the direction turns around (cosine < -0.2) or the model
  has no stable solution at the new point, and grows by half when it keeps its direction
  (cosine > 0.5; at most 1). Once the largest relative distance is below 1e-2, or after 30 such
  steps, the last eight are combined (Anderson acceleration). After 20 combined steps: the
  derivatives of T by differences at the best point, then Newton steps with Broyden corrections
  (at most 40). If these end nowhere, or a combined step meets a model without a stable solution,
  the plain steps go on from where the first combined step left them. It ends at 1e-13, or at
  1e-10 (Newton steps: 1e-8) when rounding allows no more. PLMs with many nearly collinear
  variables need the Newton steps: T is then very steep. No
  equilibrium: `hetlearn:init:equilibrium`; the likelihood treats it as a parameter value
  without a solution.
- `method = 'presample'`: the regressions of `training_ols` on the filtered values x_{t|t} of the
  quarters before `init.date`, inside `hetlearn.engine.kalman_history` (step 0 of its loop, in the
  first quarter with learning). Needs `history.mode = 'kalman'` with the stochastic start.
- `method = 'training_ols'`: OLS over `init.training_range` on the RE history the learners
  watch (`history.re_states`, sec. 5.2); R_0 = sample second-moment matrix.
- `method = 'user'`: `init.values.<x>.alpha`, `.beta` (or `.phi` vector), optional `.R`;
  anything missing falls back to `re_moments`.
- `init.date`: the period whose beliefs these are (they are phi_{t-1} for t = init.date: they
  make the BR forecast in init.date, and the first RLS update uses the data of init.date).
  With `history.learn = true` (default) the beliefs then evolve endogenously over the
  history up to the forecast origin. With `history.learn = false` the initial beliefs and
  shares apply directly at the origin (phi_origin = initial beliefs, no update at the origin).

## 5. Engine

### 5.1 RE benchmark filter (cached per model + data hash)
The extended model with all chosen `br_x = true`, n1 = 1 (= the RE model) is run through
the IRIS Kalman filter/smoother over `spec.filter_range`, from `history.start` on when that is
set (with `expectations.re_info =
'lagged'`: the RE(t-1) model of the scenario's learning set, plus the one-step
predictions, sec. 19). Output: smoothed paths of every
variable (including `x_exp1_RE`, i.e. the RE agents' forecast at each date) and smoothed
shocks. Check: the observables rebuilt from the smoothed states and shocks through the
measurement equations (`lhsmrhs`, data on the left) reproduce the data (max abs error
< 1e-8 when there are at least as many shocks as observables). Comparing the smoothed
observables themselves is vacuous: IRIS copies the data into them.

One call `filter(m, d, range, 'output', 'filter,smooth', 'meanOnly',
true)` gives both databanks, `H.smooth` (two-sided, x_{t|T}) and `H.filtered` (one-sided,
x_{t|t}: data up to t). In IRIS 20230622 (`model/filter`, `hdataobj.hdatafinal`) two
requested outputs come back as a struct with fields `.filter` and `.smooth`; one output is the
databank itself. The smoothed output is identical with or without the filter output (SW07:
max diff 0). The filtered series have no presample lag rows and start one period before the
range. Observed measurement variables equal the data in both. Where every observable is
missing (SW07 2020Q1-Q3) the filtered value is the one-step prediction and the filtered
shocks are 0. A cache without `H.filtered` (written by an older version) is filtered again and rewritten under the same name the first time it is read.

### 5.2 History stage (`history.mode = 're_smoother'`)
Learning states are run over [init.date, origin] on the RE-smoothed history. For
t = init.date .. origin:
1. realized v_t: smoothed value; f^RE_t = smoothed x_exp1_RE_t; f^BR_t = E(x,1) evaluated
   numerically with beliefs phi_{t-1} and data up to t-1 (same recursion as 4.2);
2. FE_t from f_{t-1}; fitness, shares n_t (4.5);
3. RLS update -> phi_t (4.3), projection facility (4.4).
The history itself does not depend on the learning states; agents learn while watching the
RE-smoothed economy. The time-varying Kalman filter in which the heterogeneous model is
solved every period and beliefs are updated on the filtered states (IJCB App. D) is
`history.mode = 'kalman'` (user guide 7.6); the name `'hetero_filter'` is reserved and raises
`hetlearn:options:notImplemented`.

**RE states: `history.re_states`.** `'smoothed'` (default) is the loop
above. The smoothed `x_exp1_RE_t` is the RE forecast from states estimated with data after t,
which gives the RE agents hindsight in the fitness race. `'filtered'` takes every value of the
loop from `H.filtered` instead (`hetlearn.engine.history_db`): f^RE_t = filtered `x_exp1_RE_t`
= E_t x_{t+1} from s_{t|t}, the learners' data, and the realized v_t in both fitness errors,
so the loop is one-sided. Under `'filtered'`:
- f^RE_t equals the Kalman filter's one-step prediction x_{t+1|t} of the RE model, and FE^RE_t
  is the squared one-step prediction error.
- An observed variable has filtered = smoothed = data (SW07 inflation outside 2020Q1-Q3). The
  option moves f^RE everywhere, since it depends on unobserved states. On SW07 the largest
  |filtered - smoothed| of `pinf_exp1_RE` per decade (% per quarter) falls from 0.12 in the
  1960s to 0.01 in the 2010s, then reaches 0.07 in 2020Q4, after the data gap. It moves the
  learners' data only where observations are missing.
- In a quarter without data the filtered value is the RE prediction, so FE^RE_t = 0 there (with
  `re_info = 'lagged'` from the second such quarter on: the forecast for the first was made with
  data up to t-2, its filtered value with data up to t-1).
- `history.learn = false` takes f^i at the origin from the same databank, and so does
  `beliefs.init.method = 'training_ols'`.
- The forecast stage still starts from the smoothed state at the origin (`build_shocks`), and
  the RE run is unchanged.
- `history.realtime` is orthogonal. The filtered values up to the origin do not depend on later
  data, so the history loop is the same with or without it; realtime only clips the smoother
  at the origin and moves the forecast's starting state. `'filtered'` with
  `history.realtime = true` is the fully real-time setup.
- `'inversion'` is one-sided already, so `'filtered'` with it is an error
  (`hetlearn:options:value`). A silently ignored option would give a run equal to the
  `'smoothed'` one.
- Densities, decompositions, the Ramsey continuation and `hetlearn.evaluate` need no change.
  They start from the history's end state, or run `hetlearn.run` with filters that carry both
  databanks. Their own uses of `H.smooth` (shock pools, the forecast databank) are not
  learners' information.

Tests: `tests/test_re_states.m`.

### 5.3 Forecast / scenario stage
For t = origin+1 .. origin+H:
1. Set `alpha_x, beta_x, ...` from phi_{t-1}; `n1_x = n1_{t-1}` (mode-dependent, 4.6);
   `n2_x = 1 - n1_x`.
2. `solve` (and `sstate` if the model is nonlinear). Projection facility on failure (4.4).
3. Simulate one period, t:t, from the databank holding history up to t-1 (the RE-smoothed
   history up to the origin, the scenario's own simulated values after), with this
   period's shocks (5.4) and conditions (5.5). All shocks and conditions are
   unanticipated: each period is a new linear simulation.
4. Store every variable at t. f^RE_t = x_exp1_RE_t and f^BR_t = x_exp1_BR_t.
5. FE_t, fitness, shares n_t; RLS update phi_t; projection facility.

With mode `'rational'` the result equals one IRIS `simulate` of the RE model over the whole
horizon (unanticipated shocks). This is a regression test.

### 5.4 Shocks over the forecast horizon (`cfg.shocks`)
- `source = 'none'` (default): zero shocks.
- `source = 'smoothed'`: the RE-smoothed shocks (5.1) over `shocks.range` (default: the
  forecast horizon). `shocks.exclude = {...}` zeroes some of them.
- `shocks.add = {{name, dates, values}, ...}`: added on top.
With `source = 'smoothed'` and mode `'rational'` from the smoothed state, the scenario
reproduces the data (regression test).

### 5.5 Conditions: exogenize/endogenize pairs (`cfg.conditions`)
Each condition is a struct: `variable`, `shock`, `dates`, `values`, `type`
(`'level'` | `'delta'`), `reference` (`'self'` = the same scenario run without any
conditions | a scenario id). `variable` may be a transition or a measurement variable.
In each period the engine solves for the endogenized shocks that put the exogenized
variables on target. Because each one-period simulation is linear in the shocks, the
engine builds the response matrix by unit-shock simulations and solves the linear system
(exactly determined: solve; more shocks than targets: minimum-norm; fewer: error).
Checked against IRIS `Plan` exogenize/endogenize in a test. The minimum norm is taken in units of each shock's standard deviation,
delta = S pinv(M S) gap with S = diag(`std_<shock>`) (`engine.conditions_weighting =
'std'`, default; `'none'` = unweighted pinv); the exactly determined case is unchanged.
For `'delta'`, the engine first runs the reference and sets target = reference path + delta.

## 6. Scenario files and options

### 6.1 Precedence
`hetlearn.defaults()` < `config/master_options.m` < scenario file. Unknown field names are
an error (catches typos). The full merged options are saved with every result.

### 6.2 Scenario file
A function in `scenarios/<model>/` returning `cfg`. Inheriting from another scenario is a
plain function call:

```matlab
function cfg = my_switch_pinf()
cfg = a1_re();                             % start from the RE scenario
cfg.id = 'my_switch_pinf';
cfg.title = 'Peak-inflation forecast, switching on inflation';
cfg.expectations.mode = 'switching';
cfg.expectations.variables = {'pinf'};
cfg.compare_with = {'a1_re'};
end
```

### 6.3 Option tree (defaults in brackets)
```
id, title, description, model (model folder name, e.g. 'sw07')
model_params               [''] = spec.params, or the name of a parameter function (.m file) in the
                           package folder, e.g. 'sw07_params_original' (checked by load_model)
param_values               [struct()] single parameter values that replace those of that function
forecast.origin            date (last period of data used)
forecast.horizon           [16]
expectations.mode          ['rational'] | 'learning' | 'fixed_shares' | 'switching'
expectations.variables     [{}] cellstr or 'all'
expectations.re_variant    ['anchored'] | 'model_consistent'  (sec. 11)
expectations.re_info       ['current'] | 'lagged'  (RE expectations of the learning set E_{t-1} x_{t+1}, sec. 19)
beliefs.update             ['rls'] | 'sac' | 'kf' | 'social' | 'fixed'  (sec. 4.3, 21)
beliefs.kf                 rho [0.97], sigma_v [0.003], sigma_0 [0.03], errors ['joint'] | 'separate';  'kf' only
beliefs.social             agents [Inf], probability [0.3], size [0.3], by_var.<x>, unit ['error'] | 'model',
                           memory [0.8], coefficients ['all'] | 'constant', seed [0];  'social' only
beliefs.info               ['lagged'] | 'current'  (BR information set, sec. 4.2)
beliefs.plm.default        ['ar1'] | 'ar2' | 'ar1_noconst' | 'var1';  beliefs.plm.by_var.<x>  (sec. 12)
beliefs.plm.derived.<name> linear expression in model variables  (sec. 12)
beliefs.plm.var            variables [{}] (cellstr | 'learning'), lags [1], constant [true]  (sec. 12)
beliefs.init.method        ['re_moments'] | 'equilibrium' | 'training_ols' | 'presample' | 'user'
beliefs.init.date          [first filter date + 4]
beliefs.init.values        struct
beliefs.init.training_range
gain.rule                  ['constant'] | 'koz' (sec. 18) | 'decreasing';  gain.value [0.0585];  gain.by_var.<x>
gain.decreasing            t0 [0]: gain 1/(t0 + k + 1) at the k-th update
gain.koz                   mu [0.001], gamma0 [[] = gain.value], Rg0 [0], bounds [[0.001 0.25]],
                           error ['rls'] | 'forecast', error_scale [1],
                           structure ['common'] | 'per_variable', master ['' = first learning variable]
shares.structure           ['per_variable'] | 'universal'
shares.master              name or cellstr (universal only)
shares.init_n2             [0.5]
shares.fixed_n2            scalar or struct by variable
switching.rule             ['discrete_choice'] | 'bayes'  (sec. 21)
switching.intensity        chi [0.51]  (IJCB estimate, quarterly data)
switching.memory           omega [0.6]
switching.inertia          [0]  fraction of agents who keep their type in a quarter
switching.performance      ['squared_error'] | 'score'
switching.bayes            forgetting [1], prior_obs [10];  'bayes' only
projection.facility        ['plm_alm'] | 'alm' | 'none'  (sec. 4.4; the only stabilizing device)
                           removed (error hetlearn:options:removed): projection.max_root,
                           .on_failure, .method, .scope; switching.error_scale, .error_scale_ref
engine.step                ['fast'] | 'iris';  engine.conditions_weighting ['std'] | 'none'
history.learn              [true]
history.start              [[] = first quarter of spec.filter_range]  (first quarter of the filter, every mode)
history.mode               ['re_smoother'] | 'inversion'  (sec. 15) | 'kalman'  (time-varying Kalman
                           filter of the ALM, one-step prediction errors; user guide 7.6)
history.re_states          ['smoothed'] | 'filtered'  (sec. 5.2; 're_smoother' only)
history.inversion          start [[] = beliefs.init.date], shocks [{} = every transition shock]
history.kalman.init        ['stochastic'] (asymptotic distribution, as IRIS) | 'smoothed' (P0 = 0 at
                           the RE-smoothed state before the start); 'kalman' only
history.realtime           [false]  (RE filter on data up to the origin, sec. 17; 're_smoother' only)
shocks.source              ['none'] | 'smoothed';  shocks.range [[] = horizon];  shocks.exclude [{}];  shocks.add [{}]
conditions                 struct array (5.5); replaced as a whole
density                    enabled [false], shocks [{}], sigma ['calibrated'] | 'smoothed',
                           sigma_range [[] = filter range], method ['normal'] | 'bootstrap',
                           demean [true], ndraws [200], seed [0],
                           quantiles [0.05 0.16 0.5 0.84 0.95], range [[] = horizon],
                           keep_draws [false], fast_path [true]  (sec. 14)
policy                     mode ['rule'] | 'ramsey', type ['commitment'] | 'discretion',
                           loss [pinf 1, ygap 0.5, r 0.1, dr 0; replaced as a whole],
                           discount [[] = spec.policy.discount],
                           loss_horizon [[] = forecast.horizon]  (sec. 13)
estimation                 params [{}] {name, prior, p1, p2, lower, upper, start; ...},
                           database [''], sample [[] = filter range], presample [4],
                           mode (starts [1], max_iter [300], tol [1e-5], seed [0]),
                           sampler (draws [0], chains [4], burn [0.5], acceptance [0.33], seed [0]);
                           read by hetlearn.estimate only  (sec. 20)
compare_with               [{}] cellstr of scenario ids
report.variables           [{}]  reserved; not read by the toolbox
expectations.types, expectations.transforms, shares.init, shares.fixed
                           [empty] agent types, forecast transforms, shares over N types;
                           replaced as a whole (user guide section 7)
```
The checks and meanings of these options are in `docs/USER_GUIDE.md`, section 4; the option table is on the website's
Options reference.

## 7. Public API
```
hetlearn.defaults()                  default option tree
hetlearn.load_options(cfg)           merge defaults < master < cfg, validate
hetlearn.extend_model(spec, plm)     generator (sec. 3)
hetlearn.load_model(spec, cfg)       generate if needed, load with toggles, assign, solve
hetlearn.re_filter(spec, cfg)        RE benchmark filter (5.1), cached
hetlearn.run(cfg)                    full scenario run, saves results/<id>/
                                     (call options 'save', 'results_dir', 'quiet')
hetlearn.run_files(list)             batch, returns a summary table
hetlearn.compare(ids, vars, range)   comparison tables (levels and differences)
hetlearn.find_peak(db, name, from, to)   helper for origins
hetlearn.load_spec(name), hetlearn.load_database(spec)   package and data readers
hetlearn.decompose(res|id, vars, range, opts)   shock decomposition (sec. 16)
hetlearn.evaluate(name, variants, origins, opts)   recursive real-time evaluation (sec. 17)
hetlearn.evaluate_tables(errors, opts)   metrics, relative RMSE and DM from an error table,
                                     an errors_long.csv file or an eval_<name> folder
hetlearn.re_anchor_coefficients(spec, P)   anchored-RE coefficients (sec. 11; 're_info', 'lagged': sec. 19)
hetlearn.estimate(cfg)               Bayesian estimation (sec. 20)
hetlearn.at_estimates(cfg, est)      the scenario with the estimated values
hetlearn.compare_estimates(list)     marginal likelihoods on the same data
hetlearn.plot_estimates(est)         prior and posterior densities
```
Engine stages are in `toolbox/+hetlearn/+engine/` (`core`, `state_init`, `history`,
`forecast`, `step`, `update_learning`, `shares_for_mode`, `build_shocks`,
`conditions_prepare`, `record`, `assemble`, `save_results`).

## 8. Tests (`tests/`)
Toy model: 3-equation hybrid NK (IJCB eq. 1) with an extra 2-step lead, written with mixed
lead notations (`tests/toy_nk/`). `tests/run_tests.m` runs 30 suites (580 checks; the
test models of `test_re_info` are in `tests/models/`); `run_tests({'suite', ...})` runs a subset, because the whole run
takes up to an hour. The tests do not read `scenarios/` or `results/`: SW07
runs use the test scenarios `tests/scenarios/tsw07_*.m` (calibration written out), and
the stored reference for the toolbox defaults is `tests/reference/tsw07_switch_pinf_iris.mat`
(made by `tests/scenarios/make_reference.m`; compared by test_gain G14, test_info I5,
test_inversion S3b). Internal pins stay: fast step = IRIS step, collapse tests, RE = IRIS
simulate, conditions = IRIS Plan, inversion = smoother.

| Suite | Covers |
|---|---|
| `test_options` | merge order, unknown names, enumerations, cross-field rules |
| `test_rls`, `test_switching`, `test_plm` | RLS against a hand-coded loop and OLS; eqs. 14-15; PLM systems and forecasts |
| `test_generator` | notations, comments, `x{+2}` recursion, `!if` branches with `spec.assign`, collapse tests |
| `test_engine` | period-by-period RE = IRIS simulate; conditions = IRIS Plan; fully-BR forecasts = PLM formula; non-circular timing (FE from the paths, E11); weighted shocks (E12); toy switching run = stored toy reference with `re_variant` pinned `'model_consistent'` (E9); initial beliefs `'equilibrium'` = autocorrelations of the model solved with them, also for a VAR in nearly collinear variables of SW07 (E15), `'presample'` = OLS on the filtered values (E16) |
| `test_sw07` | SW07 collapse test, smoothed-shock replay = data, template scenarios |
| `test_density`, `test_evaluate` | draws, seeds, fast path = general path, quantiles; DM kernels, real-time filters |
| `test_anchored`, `test_plm2` | anchored RE, backward simulator; VAR learning, derived regressors, AR(2) |
| `test_inversion`, `test_decompose` | RE inversion = smoother, real time by construction; decomposition = IRIS, path reconstruction, `'tv'` with the beliefs in force after the facility (C6) |
| `test_ramsey` | optimal policy against IRIS, loss accounting, multipliers at the origin |
| `test_info` | `beliefs.info = 'current'`: forecasts = IRIS `x_exp1_BR`, timing assert, unchanged RLS |
| `test_gain` | endogenous gain: recursion = a hand-coded loop, mu = 0 = constant gain bit for bit, bounds and events, signed-error behavior, `'common'` vs `'per_variable'`, `'rls'` vs `'forecast'` errors, the gain state through history, inversion, evaluation, density and Ramsey; SW07 smoke run; the decreasing gain (D1-D5: gain 1/(t0 + k + 1), missing data, running mean on a constant-only PLM, toy history and forecast) |
| `test_facility` | projection facility (sec. 4.4): AR(1) block rule under each value, one explosive block among several and order independence, block detection, unstable ALM reverts every belief, history-stage ALM check, model shares kept when reverting the beliefs is not enough (F10: the run completes, `n1_model` kept while `n1` moves, `'tv'` rebuilds the paths), `almUnstable` (no earlier solved model) and `noSolution` errors, the explosive no-lead path under `'none'`, endogenous gain at revert periods, which stages solve |
| `test_re_states` | `history.re_states` (sec. 5.2): default = the stored reference run, filtered databank, f^RE = IRIS prediction, the 2020Q1-Q3 data gap, realtime orthogonal, `history.learn = false`, `training_ols` |
| `test_re_info` | `expectations.re_info` (sec. 19): options; SW07 RE(t-1) model = hand-written IRIS reference and Dynare `EXPECTATION(-1)`; closed form; n1 = 1 collapse; end-to-end runs (f^RE = independent two-step forecasts) and every stage; default files and runs unchanged |
| `test_kalman`, `test_ntypes`, `test_transforms`, `test_anchor` | the Kalman history (K1-K8), N agent types, forecast transforms, the generalized anchor (user guide section 7) |
| `test_learning_rules` | sample autocorrelation learning and the Kalman filter (sec. 21): recursions = independent loops, limits with known formulas, toy runs, every stage, likelihood; the learning equilibria of Hommes and Zhu (2014) and Hommes, Mavromatis, Ozden and Zhu (2023) |
| `test_heuristics` | rules with `self{-k}` and `mean`, inertia, the score, Bayesian weights (sec. 21): formulas, toy runs, every forecast from the first quarter on = the rule written out, every stage, likelihood; the asset market of Anufriev and Hommes (2012), the figures of Assenza et al. (2021), Table 1 of Evans et al. (2013) |
| `test_level_types` | level-k types (sec. 21): coefficients = nested solutions, toy and SW07 runs, beliefs from earlier quarters, IRIS step = fast step, decomposition, density, likelihood, what is refused; the announcement effects of Evans, Gibbs and McGough (2025) |
| `test_social` | social learning (sec. 21): simulated agents = the algorithm agent by agent, the formula for very many agents = integrals and simulated pairs, spread and speed limit, units and order of the regressors, toy runs, projection facility, every stage, likelihood; the solution, the algorithm and variances of Grimaud, Salle and Vermandel (2025) |
| `test_estimation` | priors, search, Hessian, sampler and marginal likelihoods on functions with known results; likelihood = IRIS and = `hetlearn.run`; the whole call, its pieces and what uses them; published posterior of the An and Schorfheide model (sec. 20) |
| `test_br_regression` | frozen regression: a scenario without the section-7 options gives the stored results (to 1e-9) |

## 9. Outputs (`results/<id>/`)
- `results.mat`: `cfg` (merged), `paths` (databank, history + horizon, all variables incl.
  observables; `x_exp1_BR` over the history = the BR agents' history-stage forecasts),
  `learning` (per PLM target incl. auxiliary PLMs: belief paths by parameter name, R
  diagonal, gain; learning variables also n1, n2 (shares at the end of t), n1_model (share
  in the model in t), zeta, own squared FE, f^RE, f^BR), `events` (table), `meta`
  (timestamps, IRIS version, hashes, runtime).
- `observables.csv`, `paths.csv` (transition variables, horizon), `learning.csv` (long),
  `events.csv`; `compare_<id>.csv` for each `compare_with` entry (differences of the
  observables over the horizon). Dates as text, e.g. `2022Q3`.
- `loss.csv` (and `res.loss`) for every run of a package with `spec.policy` (sec. 13);
  `density.mat`, `density_quantiles.csv`, `density_events.csv` with `density.enabled`
  (sec. 14); `decomposition.csv` after `hetlearn.decompose` (sec. 16).
- `hetlearn.evaluate` writes `results/eval_<name>/` (sec. 17).
- `hetlearn.estimate` writes `estimation.mat`, `estimates.csv`, `estimation_loglik.csv`,
  `estimation_densities.csv`, `estimation.txt` and the folder `estimation/` (sec. 20).
- Share names: options give the BR share (`init_n2`, `fixed_n2`); the model has `n1_<x>`
  (RE) and `n2_<x>` (BR); results hold `n1`, `n2` (discrete-choice shares at the end of t)
  and `n1_model` (RE share in the model in t); summary CSVs and density outputs use
  `n2_model` = 1 - `n1_model`.

## 10. Reporting conventions
Model units: growth rates and inflation in percent quarter on quarter, `robs` in percent per
quarter, `labobs` in 100 x log deviation. Reports show growth, inflation and the policy rate
annualized (x4), hours as is. Labels and transformations come from `spec.report`.

---------------------------------------------------------------------------------------

# Part II: extensions

The anchored RE variant, more PLMs, Ramsey policy, density forecasts, the history backed out
with the learning model, shock decompositions, recursive forecast evaluation, the endogenous
gain and the RE information set. The agent types, forecast transforms and the Kalman history
are described in the user guide, section 7.

## 11. RE variants (`expectations.re_variant`)
- Default: `'anchored'`; `'model_consistent'` is the alternative. Tests that check the model-consistent variant
  pin it (`re_variant = 'model_consistent'`).
- `'model_consistent'` (sec. 4.1): `x_exp1_RE = x{+1}` in the heterogeneous
  economy; the model is re-solved every period given the current beliefs and shares.
- `'anchored'` (default; IJCB sec. 2.3.1): RE agents use the forecast of the pure-RE model,
  evaluated at the current state of the heterogeneous economy:
  `x_exp1_RE_t = k_x + sum_j c_{x,j} s_{j,t}`, where `s_t` is the predetermined
  (backward-looking) state vector of the original RE model in IRIS's solution (current
  values of variables that appear with lags, IRIS auxiliary lags such as `y{-1}`, the
  exogenous processes), and `E_t x_{t+1} = k_x + c_x' s_t` on the RE solution. The
  coefficients are computed by the toolbox from the RE solution (from `sspace`/`xVector`,
  checked against unit-perturbation simulations) and enter the model as parameters named
  `are_<x>__<v>` (current), `are_<x>__<v>_l<k>` (lag k) and `are_<x>__const`. They are
  recomputed whenever the RE model's parameters change.
- Generator: inside each `!if br_x` block, `!if re_anchored` selects the anchored
  equation, `!else` keeps `x_exp1_RE = x{+1}`. `re_anchored` is a global model-file toggle
  set from the option. One generated file serves both variants.
- Collapse test (3.4) is extended: with `re_anchored = true` and every `n1 = 1`, the
  extended model reproduces the RE model's IRFs (< 1e-10).
- Existence: when every forward-looking variable is a learning variable, the anchored
  model has no leads, so a solution exists for any beliefs and shares, possibly explosive.
  IRIS `solve` rejects explosive solutions even in purely backward models (NO_STABLE), so the engine then simulates with its own backward recursion from
  the first-order system matrices (`system(m)`), `hetlearn.engine.backward_simulate`, and
  logs an `explosive` event with the largest root. This is the
  `projection.facility = 'none'` case; under `'alm'` and `'plm_alm'` a backward root above
  1 is an unstable ALM (sec. 4.4: beliefs reverted, then the previous model shares kept;
  `hetlearn:engine:almUnstable` only without an earlier solved model). If
  leads remain (some forward-looking variable is not learning) and `solve` fails, the
  projection facility of 4.4 applies.
  The backward simulator must equal IRIS `simulate` whenever IRIS has a solution (test).
  The trigger is the active model, not the learning list:
  `get(m,'maxLead') = 0` and a linear model. A variable with a lead of 2 or more keeps
  `x_exp2 = x_exp1{+1}` (3.2), so such a model keeps leads even when every variable learns
  (the toy `nk3` with `pie{+2}`; SW07 has only 1-step leads). `solve_model` stores the
  backward system in the IRIS model's user data and reports success; `step` simulates
  with it and returns the `explosive` event, which `forecast` appends. The state vector is IRIS's `xbVector`, which also holds measured variables
  without lags (their coefficients are 0).
- History under `re_smoother` is the same for both variants (the RE-smoothed path
  satisfies both). The RE filter model carries the `re_anchored` toggle of the
  scenario (own cache file); the smoothed history equals the model-consistent one to
  1e-13 (toy test).
- With `expectations.re_info = 'lagged'` both variants use information up to t-1; the
  anchored coefficients then come from the RE(t-1) model of the learning set (sec. 19).

## 12. More perceived laws of motion (`beliefs.plm`)
- `'ar2'`: univariate AR(2) with constant.
- Per-variable regressors: `beliefs.plm.by_var.<x>.regressors = {'pinf{-1}', ...}`,
  `.constant`.
- Derived regressors: `beliefs.plm.derived.<name> = '<linear expression in
  current-dated model variables>'`, e.g. `derived.ygap = 'y - yf'`. The generator adds a
  transition variable `<name>` with equation `<name> = <expr>;` (outside every toggle;
  a name collision is an error). Derived variables can be regressors at any lag >= 1 and
  get auxiliary PLMs like any other regressor. The expression may use declared
  names, numbers, + - * / and parentheses only (no subscripts or functions) and must
  reference a transition variable; derived variables may also be VAR members.
- VAR learning: `beliefs.plm.var = struct('variables', <cellstr | 'learning'>,
  'lags', 1, 'constant', true)`. Every variable in the set gets the PLM equation
  `v_t = alpha_v + sum_{u in set} sum_{l=1..p} beta_{v,u,l} u_{t-l}`; learning variables in
  the set use it for their expectations, other members are auxiliary equations of the same
  VAR. Shorthand `beliefs.plm.default = 'var1'` = VAR(1) over the learning set. A `by_var`
  entry for a VAR member is an error. The BR forecast is the VAR's own two-step forecast
  (the recursion of 4.2). RLS equation by equation (common regressors, so identical to
  system RLS); projection facility on the VAR companion; initial beliefs from RE moments.
  `hetlearn.load_model` resolves `'learning'` and `'var1'` to the scenario's
  learning variables before calling the generator (which gives every forward-looking
  variable a primary PLM), so the generated file depends on the learning set; regressors
  are ordered lag first, then members in the order given.

## 13. Ramsey policy (`policy.*`)
- `policy.mode = 'rule'` (default) | `'ramsey'`; `policy.type = 'commitment'` (default) |
  `'discretion'`; `policy.loss` = weights by target name; `policy.discount` (default from
  the spec).
- Model spec: `spec.policy.instrument` (`'r'`), `spec.policy.rule_label` (label of the
  rule equation to switch off), `spec.policy.targets` (struct of target expressions; SW07:
  `pinf: 4*pinf`, `ygap: y - yf`, `r: 4*r`, `dr: 4*(r - r{-1})`), `spec.policy.discount`.
- Generator: the rule equation is wrapped in `!if ~ramsey ... !else
  min(<discount>) sum_k w_<k>*(<target_k>)^2; !end`, weights `w_<k>` declared as
  parameters. Loaded with `Model.fromFile(..., 'optimal', {'type', <type>})`.
- IRIS fix: the optimal-policy parser of IRIS 20230622 fails on MATLAB R2025a (non-scalar
  colon operand in `model.Insertable/insert`). The toolbox ships a shadow copy
  `toolbox/iris_patches/+model/Insertable.m` (`where = where(1)`) that `setup_paths` puts
  ahead of IRIS. The IRIS installation is not modified. Test: the commitment
  targeting rule pi_t + (lambda/kappa)(y_t - y_{t-1}) = 0 holds to 2e-15 on a 3-equation
  NK model; discretion gives pi_t + (lambda/kappa) y_t = 0 to 4e-15.
- Timing: the history is always the rule-based RE filter (the estimated model). The Ramsey
  model applies from the forecast origin; Lagrange multipliers (IRIS `Mu_Eq<k>`) start at
  zero at the origin (the plan starts there) and their lags are carried forward. With
  learning, the planner treats the current PLM coefficients and shares as permanent
  (anticipated utility), re-optimizes every period and honors past multipliers.
- Loss accounting: every scenario reports the discounted loss over the horizon,
  `sum_h discount^h sum_k w_k target_k^2`, with the scenario's weights (rule scenarios use
  `policy.loss` too, so rule and Ramsey runs can be compared with the same weights).
- Implementation (generator version 3; `hetlearn.policy.*`):
  - The wrap is `!if ramsey <loss>; !else <rule> !end` (same as above). The discount is
    written as `(1 - ramsey_disc_on)*(<spec discount>) + ramsey_disc_on*ramsey_disc`, so
    `policy.discount` (a number) needs no new file. `ramsey_disc_on` and `ramsey_disc` are
    declared with the `w_<k>` in a trailing parameter block. IRIS accepts
    `$cbetabar$*$cgamma$` (0.997561 at swX1). The reference file is never wrapped and the
    collapse test runs with `ramsey = false`. A missing label sets `meta.policy.ok =
    false` and is an error only for mode `'ramsey'`. Without `spec.policy` the output is
    unchanged (SW07 file identical to version 2).
  - `policy.loss` replaces the default struct (it is not merged); targets not named get
    weight 0.
  - The loader solves the rule model first and keeps it in `info.policy.rule_model`. The
    RE-moment initial beliefs and the error scales come from the rule model, so the
    history and the origin state equal those of the rule run. `re_filter` always loads
    mode `'rule'`, and when it is passed a Ramsey model (`hetlearn.evaluate`) it filters
    with that model's rule model. Anchored RE uses the coefficients of the rule-based RE
    model: anchored agents keep the estimated reduced form.
  - The multipliers enter the RE history as zero series (`hetlearn.policy.prepare` in
    `run`); `hetlearn.policy.forecast_setup` (called from `forecast`) sets them to 0 at
    and before the origin.
  - The generator finds the rule-only names: rule variables used only in their own law
    of motion, and shocks used only in those equations (SW07 `ms`, `em`; toy `e_r`).
    Shocks or conditions on them run with no effect, with one warning per run.
    Conditions whose endogenized shocks are all rule shocks keep only their rule-only
    targets.
  - `res.loss` (`hetlearn.policy.loss`) holds the total, the contribution of each target,
    per-period values and the discount, and is also written to `loss.csv`. When
    `policy.loss_horizon` > H, the loss is evaluated on a continuation of the scenario
    from `res.state`: zero shocks, no conditions, learning on. In the toy, this equals a
    200-quarter forecast to 1e-10.
  - Discretion in IRIS (leads taken as given) is indeterminate (MULTIPLE_STABLE) at some
    parameter points: the toy at base parameters with an `r` weight, any learning
    variable at the RE point (n1 = 1, zero beliefs, where `load_model` solves), and SW07
    RE. Interior shares do solve. Commitment solves in every case tested. On the
    textbook toy the discretion rule holds to 2.5e-16.

## 14. Density forecasts (`density.*`)
- `density.enabled` (false), `density.shocks` (cellstr, required), `density.sigma =
  'calibrated'` (model std) | `'smoothed'` (sample std of the RE-smoothed shocks over
  `density.sigma_range`, default the filter range), `density.method = 'normal'` |
  `'bootstrap'` (resample whole dates of the RE-smoothed shocks jointly), `density.ndraws`
  (200), `density.seed` (0), `density.quantiles` ([0.05 0.16 0.5 0.84 0.95]),
  `density.range` (default the horizon), `density.keep_draws` (false).
- Draws are added on top of the scenario's own shocks and conditions, unanticipated.
  Each draw is a full period-by-period run from the same origin state (history computed
  once). For a constant model (mode `'rational'` with no conditions) one linear simulation
  per draw may be used; it must equal the general path (test).
- Outputs in `results/<id>/`: `density.mat` (quantiles and mean of every observable and of
  n2, alpha, beta per learning variable; draws if kept), `density_quantiles.csv` (long),
  `density_events.csv` (per draw: `draw, status`, the event counts in the fixed order
  `projection_plm, projection_alm, projection_alm_shares, explosive_events, rls_missing,
  shares_nan, gain_bound`,
  then `max_abs, message`). Draws that
  explode (any |value| > 1e6) are excluded from the quantiles and counted; a draw the
  facility stops (`almUnstable`, `noSolution`) is an `'error'` draw with its message.
- Implementation: `hetlearn.engine.core` returns a forecast-stage bundle F (origin
  state, starting databank, conditions, model); `hetlearn.density.run` adds each draw to
  the scenario's shocks at `density.range` (dates outside the horizon ignored) and calls
  `hetlearn.engine.forecast` from F with the point forecast's period-1 solve reused
  (`fopt.warm`). Conditions keep their targets, so endogenized shocks offset draws on the
  same shock. Fast path (`density.fast_path`, default true): one IRIS simulate per draw,
  learning diagnostics replayed on the simulated path (= general path, test). Random
  numbers from `RandStream('mt19937ar', 'Seed', seed)` draw by draw (global stream
  untouched). Bootstrap draws are demeaned over `sigma_range` unless `density.demean =
false`; `density.sigma` is then unused. Draws whose
  forecast stage errors count as `'error'` and are excluded too. Quantiles: own helper
  `hetlearn.density.quantile`, same definition as the Statistics Toolbox default. Summarized
  series: observables, `n2_model_<x>` and the PLM coefficients of each learning variable
  (q, mean, std, point; report units x `spec.report.scale`). `density.mat` holds variable
  `density`; the mean is not in the CSV. `res.density` is in memory only (not in
  `results.mat`); a run without density deletes old density files of that id. SW07:
  0.07 s per draw (fast path), 0.6-0.8 s per draw (general path, 16 periods).

## 15. History backed out with the learning model (`history.mode = 'inversion'`)
- Symmetric to forecasts: the history is simulated one period at a time with the learning
  model, exogenizing every observable at its data value and endogenizing
  `history.inversion.shocks` (default: every transition shock; at least as many as
  observables, minimum norm if more). Same step as a forecast period (5.3) with these
  conditions: beliefs and shares in the model, solve (projection facility, sec. 4.4), solve
  for the shocks, then fitness, shares and RLS from the model's own `x_exp1_RE` / `x_exp1_BR`.
- `history.inversion.start` (default `beliefs.init.date`); state before the start from the
  RE smoother; learning states from `beliefs.init`.
- Outputs: the backed-out history (all variables and shocks) and learning paths over
  [start, origin]; the forecast starts from this history.
- Check: mode `'rational'` inversion from the smoothed state reproduces the RE-smoothed
  shocks (report the max difference over the sample; target < 1e-8).
- Implementation: the loop is in `hetlearn.engine.history` and calls
  `hetlearn.engine.step` (observables with data at t as targets) and
  `hetlearn.engine.update_learning`; solves go through `hetlearn.engine.facility`, shared
  with `hetlearn.engine.forecast`. A start after
  `beliefs.init.date` first runs the 5.2 learning on the smoothed history up to start-1;
  a start before it, or `history.learn = false`, is an error. Data come from the RE
  filter's `H.data`. Ramsey scenarios back out the history with `info.policy.rule_model`
  (untested). `res.inversion` holds the parameter values in the model each period
  (`params`, `param_names`), observable misses, the distance of the shocks and paths from
  the smoothed ones, solves and runtime. `res.meta.history_mode`, `res.meta.engine_step`.
  Checks: toy RE inversion = smoothed shocks to 7e-14; SW07 1966Q1-2026Q2 (242 quarters)
  to 2.1e-13 (paths 4.4e-12), flat over the decades, so rounding does not grow (no
  invertibility problem with 7 shocks for 7 observables). Runtime with `engine.step =
  'fast'` (the default): 6.5-7 s (RE), 5-9 s (switching on pinf); with `'iris'` each period
  costs about 0.25 s (9 simulations): 77 s for the RE inversion (same 2.1e-13). These SW07
  figures were measured with the 2020Q1-Q3 quarters in the data; every observable is now NaN
  there. The inversion has nothing to exogenize in those quarters, so it now equals the RE smoother only
  up to 2019Q4; `test_inversion` S1 checks the shocks there (below 1e-8).
- Evaluation (17): one inversion per variant to the last origin on the full-sample RE
  filter (it only supplies the state before the start), state kept at every origin
  (`ctx.inv_snapshots`); each forecast starts from it (`ctx.history_cache` of
  `hetlearn.engine.core`). Self references of delta conditions reuse the history.
- Engine step: `engine.step = 'fast'` simulates each period from the state-space
  solution (`sspace(m, 'triangular', false)`, cached in the model's user data at each
  successful solve) with the exact response matrix for conditions; = IRIS to rounding
  (1e-14 per period). Default `'fast'`: not
  bit-identical to `'iris'` (8.9e-16 on the toy reference of test_engine E9; 1.5e-12 on
  an SW07 switching run on inflation), so the bit-identity tests use 1e-10 and test_inversion S3b
  pins `'iris'` = `results/` exactly.

## 16. Shock decomposition (`hetlearn.decompose`)
- `D = hetlearn.decompose(res, vars, range, opts)`; default vars `{'pinfobs', 'dy'}` as
  deviations from their RE steady state.
- RE: IRIS contributions (`simulate(..., 'contributions', true)`) from the start of the
  history: one component per shock plus initial conditions.
- Learning (inversion history): time-varying linear decomposition with the realized model
  of each period: component paths `x^c_t = Phi_t(x^c_{t-1}, eps^c_t)` without constants
  (one-period simulate with `'deviation', true`), c in {each shock, initial conditions};
  "beliefs and constants" = total deviation minus the sum of the components (the
  time-varying intercepts and their propagation). Additive by construction; on the RE
  model it must equal the IRIS decomposition (test).
- `opts.groups` (struct of shock groups); output long CSV (scenario, date, variable,
  component, value, report units).
- Implementation: `opts.method = 'auto'` uses IRIS for mode `'rational'` and the
  time-varying (`'tv'`) decomposition otherwise. The `'tv'` periods use the state-space
  matrices of each period's solution directly (the deviation form of the one-period
  simulate, without constants; the backward system when IRIS has none) instead of one
  simulate per component. The model in force: the RE model before the learning model
  applies (the RE-smoothed history), `res.inversion.params` over the inversion, and over
  the forecast horizon phi_{t-1} and `n1_model(t)` from `res.learning`, which records the
  beliefs in force after the projection facility, reverted ones included (sec. 4.4; test
  C6). The decomposition starts at the first date with initial
  conditions in `res.paths`; the RE steady state is computed from the RE model's
  state-space solution. Components: each shock (model order) or group, `init`,
  `beliefs_constants`; the CSV (`results/<id>/decomposition.csv`) adds `total` rows and
  has columns `value_model`, `value_report`. Checks: RE `'tv'` = IRIS (toy 1.2e-13, SW07
  2e-13); the period matrices with constants rebuild the paths (SW07 8.5e-13). Ramsey
  results are rejected for now. SW07 2019Q1-2026Q2: 0.6-1.8 s (IRIS), 3-5 s (`'tv'`,
  242 solves).
- The CSV has a last column `label` ('intercept channel (perceived means)' for
  `beliefs_constants`, model-file shock labels). Reading: slope beliefs and shares act inside every shock component through each
  period's transition matrices; `beliefs_constants` is the intercept channel only.

## 17. Recursive forecast evaluation (`hetlearn.evaluate`)
- `E = hetlearn.evaluate(name, variants, origins, opts)`: variants = scenario function
  names; for each variant and origin the scenario is run with that origin, horizon
  `opts.horizon` (default 8) and zero future shocks.
- Real-time information: with `history.mode = 're_smoother'` the RE filter and smoother
  are rerun on data truncated at the origin (cached per origin, shared across variants);
  with `'inversion'` one full-sample inversion is real time by construction and each
  forecast starts from its state at the origin. Parameters stay at the full-sample
  estimates.
- Errors `actual - forecast` in report units for every observable and h = 1..H; metrics by
  variant, variable and horizon: RMSE, mean error (bias), MAE, n; relative RMSE against
  `opts.benchmark` (default the first variant); Diebold-Mariano test (`opts.dm`,
  default true; the kernel is described below).
- Outputs in `results/eval_<name>/`: `errors_long.csv`, `metrics.csv`,
  `relative_rmse.csv`, `dm.csv`, `settings.mat`.
- Implementation: option `history.realtime` (default false; `evaluate` sets it
  through `opts.realtime`, default true) makes `hetlearn.run` call `hetlearn.re_filter(...,
  'end', origin)`: every database series clipped at the origin, filter over [filter start,
  origin], cache `generated/refilter_rt_<date>_<hash>.mat` with the hash over the clipped
  data. Each variant gets zero shocks, no conditions, density off and no comparisons;
  its model is loaded once and every origin's filter is computed once and passed to
  `hetlearn.run` (`'model'`, `'filter'` call options). Targets without data are skipped.
  Relative RMSE and DM use the targets both variants have; DM loss differential
  `e_variant^2 - e_benchmark^2`, h-1 autocovariances; kernel `opts.dm_kernel`: `'uniform'` gamma_0 + 2 sum_{k<h} gamma_k (the rectangular
  estimator for which HLN derived their factor; default when `dm_hln` is true; Bartlett
  fallback where it is not positive, `kernel` column `bartlett_fallback`) or `'bartlett'`
  weights `1 - k/h` (default without `dm_hln`); with `opts.dm_hln` (default
  true) the Harvey-Leybourne-Newbold factor sqrt((n + 1 - 2h + h(h-1)/n)/n) and
  t(n-1) p-values, else p = `erfc(|DM|/sqrt(2))`. The tables come from
  `hetlearn.evaluate_tables(errors, opts)`, which also rebuilds them from a saved
  `errors_long.csv` (+ `settings.mat`) without re-running forecasts. `opts.subsamples` are target-date ranges
  (`sample` column). Inversion variants: see 15. Findings: on the toy, data changed after the origin move the full-sample
  forecast by only ~3e-14 (later data uninformative there; the test uses data changed AT
  the origin as its control); on SW07 the real-time filter moves the 8-quarter forecasts
  by up to 0.12-0.18 pp annualized (inflation, growth, policy rate; origins 2010Q1,
  2015Q1, 2020Q1). SW07 2010Q1-2024Q2, H = 8, 2 variants: 116 runs in about 90 s.
- With `history.re_states = 'filtered'` (5.2) the real-time filters supply `H.filtered`
  as well. The variant's history loop is then the same as on the full-sample filter, and
  the real-time part is the forecast's starting state.

## 18. Endogenous gain (`gain.rule = 'koz'`)
Kostyshyna, Özden and Zhang (2024, "Endogenous Credibility and Wage-Price Spirals", Bank of
Canada Staff Working Paper 2024-14), eq. (9), the adaptive
step-size algorithm of Kostyshyna (2012). For each gain process, after x_t is realized:

    gamma_t = P[ gamma_{t-1} + mu * Rg_{t-1} * FE_t ]
    Rg_t    = (1 - gamma_{t-1}) * Rg_{t-1} + FE_t

P projects onto `gain.koz.bounds`. The RLS update at the end of t (sec. 4.3; their eq. 8)
uses g = gamma_{t-1}.

**Timing in `hetlearn.engine.update_learning`, period t.** (1) Errors from phi_{t-1}: the
residual of every PLM equation and the signed BR error x_t - f^BR_{t-1}. (2) `g =
rule('gain', S.gain, errors, opts.gain)`. (3) RLS and the projection facility. (4) A separate
block, `[S.gain, ev] = rule('update', S.gain, errors, opts.gain)`, whatever the facility did
with the candidates: the error is observed either way, so a reverted belief update does not
revert the gain. With `beliefs.update = 'fixed'` the gain is frozen.

**Interface.** Every rule answers four calls: `'fields'` (extra series it records),
`'init'`, `'gain'` and `'update'`. Its state lives in `S.gain`, so every stage that carries
the learning state (history, inversion, forecast, density draws, evaluation origins, the
Ramsey continuation) carries the gain.

**Options and the choices behind them:**
- Signed error: the paper's text says the gain rises when errors keep their sign and falls
  when they alternate, which squared errors cannot do.
- `gain.koz.error`: `'rls'` (default), the PLM's one-step residual v_t - phi_{t-1}' z_{t-1},
  the error of the RLS update itself; or `'forecast'`, the BR agents' expectation error
  x_t - f^BR_{t-1} (a two-step error under `beliefs.info = 'lagged'`; auxiliary equations
  use their residual).
- `gain.koz.bounds` [0.001 0.25]: Kostyshyna (2012) projects the gain onto an interval; Kostyshyna, Özden and
  Zhang give none. A `gain_bound` event is logged in each period a bound binds; Rg is not
  projected.
- `gain.koz.error_scale` [1]: mu is scale dependent, and FE enters both equations, so mu
  effectively scales with error_scale squared: a scale of 4 (annualized percent) works like
  a 16 times larger mu.
- `gain.koz.structure`: `'common'` (default; their footnote 7, one process for every PLM
  equation, driven by the error of `gain.koz.master`, default the first learning variable; a
  list = the mean of the scaled errors) or `'per_variable'` (one process per PLM equation,
  auxiliary ones included, each driven by its own error).
- `gain.koz.Rg0` [0]: the derivative of the initial estimate with respect to the gain; the
  paper is silent. `gain.koz.gamma0` [[] = `gain.value`]; `gain.koz.mu` [0.001], >= 0
  (mu = 0 reproduces the constant gain bit for bit).
- Their Table 1's "R0 = 0.001" is the initial RLS moment matrix (0.001 x I), not Rg_0. It needs
  no new option: `beliefs.init.method = 'user'` with only `beliefs.init.values.<x>.R` set
  keeps the RE-moment phi and replaces R.

**Outputs.** `gain` (the gamma used in t) and `gain_R` (Rg_t) per PLM equation in
`res.learning.<x>` and `learning.csv`; `gain_bound` events; the final state in
`res.state.gain`. Constant-gain runs record no `gain_R`. Tests: `tests/test_gain.m`.

## 19. RE information set (`expectations.re_info`)

The learners have a t and a t-1 information set (`beliefs.info`), while the RE fixed point
uses period-t information only; `'lagged'` gives the RE agents t-1 information.

**Definition.** `'current'` (default, unchanged): the RE expectation of a learning
variable x is E_t x_{t+1}. `'lagged'`: it is E_{t-1} x_{t+1}, formed with information up
to t-1, for every x in the learning set (`expectations.variables`). Expectations of the
other variables stay E_t. This is the RE counterpart of `beliefs.info = 'lagged'`: the
forecast made in t of x_{t+1} uses information up to t-1, so the RE agents' fitness error
FE^RE_t = (x_t - f^RE_{t-1})^2 is a two-step-ahead error, like the lagged learners'. In a
lagged scenario every RE object refers to the RE(t-1) model of its learning set: the
original model with E_{t-1} x_{t+1} in place of E_t x_{t+1} for the learning set, solved
as an RE fixed point with t-1 information. That model is the RE benchmark (mode
`'rational'`), the anchored RE agents' model, the RE filter and smoother of the history,
and the source of the RE-moment initial beliefs (the loaded model at n1 = 1).

**Construction.** `hetlearn.extend_model(spec, plm, 're_info', 'lagged')` writes its own
file, `generated/<name>_ext_<plmtag>_relag.model` with `_relag_meta.mat` (generator
version 5; meta fields `re_info`, `re_chain`, `collapse_lagged_sets`). The default files
keep version 4 and are byte-identical to the output without the option (test T6a). The lagged file
equals the default one except inside each `!if br_x` block:

```
x_exp1 = n1_x*x_exp1_RE + n2_x*x_exp1_BR;
!if re_anchored
    x_exp1_RE = are_x__const + sum_j are_x__<s_j>*s_j{-1};    % every state one period earlier
!else
    x_exp1_RE = x_REt2{-1};
    x_REt2 = x_REt1{+1};
    x_REt1 = x{+1};
!end
```

x_REt1_t = E_t x_{t+1} and x_REt2_t = E_t x_REt1_{t+1} = E_t x_{t+2}, so x_exp1_RE_t =
x_REt2_{t-1} = E_{t-1} x_{t+1}; the chain variables are declared under `!if
~re_anchored`. IRIS 20230622 accepts `x{+2}` directly, but it then adds a lead element
`x{1}` to the transition vector, which the fast step cannot read; the chain keeps every
lead at +1 (the closed-form test T3 matches to 6e-16). With mode
`'model_consistent'`, x_REt2 comes from the heterogeneous model in force at t-1, so
x_exp1_RE_t is the forecast the RE agents made at t-1 under anticipated utility, and it
is predetermined in t. A learning variable with a lead of 2 or more is an error under
`'lagged'` (`hetlearn:load_model:reInfo`): its `x_exp2 = x_exp1{+1}` would keep period-t
information.

**Anchored RE agents with t-1 information (derivation).** Write the solution of the RE(t-1)
model (the model-consistent lagged model at n1 = 1, zero beliefs) as [xf; xb]_t = T xb_{t-1}
+ K + R e_t, with xb = (s, z): s the original model's states (`meta.re_states`, the same
names as for `'current'`; they keep their lag structure) and z the chain states, z_{x,t} =
x_REt2_t (one per learning variable). Iterating two periods from the state at t-1,

    E_{t-1} x_{t+1} = K_x + T_x (K_b + T_b xb_{t-1}) = k_x + C_s(x,:) s_{t-1} + C_z(x,:) z_{t-1},

which holds for any xb_{t-1}. The RE agents evaluate it at the heterogeneous economy's
state at t-1. The original states map by name: the economy's own variables at t-1, with
auxiliary lags one period further back. The chain state z_{t-1} = E_{t-1} x_{t+1} is the RE
agents' own forecast formed with information up to t-1, and in the heterogeneous economy
that object is x_exp1_RE_t itself. Stacking the learning set, f_t = k + C_s s_{t-1} + C_z
f_t, so

    x_exp1_RE_t = (I - C_z)^{-1} (k + C_s s_{t-1}),

a linear function of predetermined variables dated t-1 and earlier, with nothing the
heterogeneous model does not have. On the RE(t-1) path the date-(t-1) equation z_{t-1} =
E_{t-1} x_{t+1} is the same fixed point, so the anchored model at n1 = 1 is the RE(t-1)
model: the anchored and model-consistent lagged models agree at n1 = 1 (SW07 {pinf}
4.5e-13, every lead-1 variable learning 7.6e-14, toy 1.7e-14). SW07 {pinf}: C_z = 0.139
(the agents' own lagged forecast enters x_t's equations and through them x_{t+1}); in the
closed-form test model C_z = 0. Other states of the lagged model (PLM lags, derived
regressors) carry zero coefficients at n1 = 1 (checked, error above 1e-12); a singular
I - C_z is an error.

- `hetlearn.re_anchor_coefficients(spec, P, 're_info', 'lagged', 'model', mMC, 'vars',
  learnVars, 'states', meta.re_states, 'chain', meta.re_chain)` returns the values of the
  same `are_x__*` parameters (0 for variables outside the learning set), checked against
  two-period unit-perturbation simulations of mMC (SW07 2e-16). `hetlearn.load_model`
  loads mMC (the lagged file with `re_anchored = false`, n1 = 1) for every anchored lagged
  scenario, since the coefficients depend on the learning set, and checks the IRFs of the
  anchored and model-consistent models against each other (< 1e-10;
  `info.re_info_check`).
- Alternative, not built: map z_{t-1} to the aggregate
  expectation that entered the economy, x_exp1_t = n1 x_exp1_RE_t + n2 x_exp1_BR_t. With one
  learning variable, x_exp1_RE_t = (k + C_s s_{t-1} + C_z n2 x_exp1_BR_t) / (1 - C_z n1):
  the RE agents would then know and use the learners' forecast in their own. Both versions
  coincide at n2 = 0. Mapping z_{t-1} to x_exp1_RE_{t-1} (a forecast of x_t, not x_{t+1})
  would mismatch the forecast target.

**Collapse test of a lagged file** (`collapse_test_lagged` in `extend_model`; n1 = 1, zero
beliefs, IRFs of every original variable to every shock, 40 periods, < 1e-10): (1) every
br = false reproduces the original model (`collapse_maxdiff(2)`; SW07 3.4e-13); (2) every
forward-looking variable with max lead 1 learning, `re_anchored = false`: the RE(t-1) model
of that set must solve (SW07: all 12, determinate); (3) the same with `re_anchored = true`
reproduces (2) (`collapse_maxdiff(3)`); (4) (2) with `br_info_current = true` reproduces (2)
(`collapse_info_maxdiff`). `collapse_maxdiff(1)` is NaN (with lagged RE information the
extended model differs from the original by construction). If (2) has no unique stable
solution for the whole set, (2)-(4) run one variable at a time.

**RE history (5.1-5.2).** `hetlearn.re_filter` keeps the scenario's learning set for a
lagged scenario (not `'all'`: the RE(t-1) model depends on it) with the scenario's
`re_variant`; the cache key changes through the `_relag` model text and the assign struct
(learning-set toggles), so the default caches are untouched. The same filter call also
returns the one-step predictions x_{t|t-1} (`'output', 'pred,filter,smooth'`; `H.predicted`,
lagged caches only). f^RE_t in the history is the RE agents' forecast made in t of x_{t+1}
with information up to t-1:
- `'smoothed'`: H.smooth.x_exp1_RE(t) = E_{t-1} x_{t+1} at the smoothed state at t-1 (the
  smoothed path satisfies the model, so this equals the two-step forecast from s_{t-1|T};
  test 8.4e-13 against the hand-written reference).
- `'filtered'`: H.predicted.x_exp1_RE(t) = E[x_exp1_RE_t | data to t-1] = E[x_{t+1} | data to
  t-1] (x_exp1_RE_t is a function of the t-1 state), the filter's two-step prediction of
  x_{t+1} (test 5.1e-13 against IRIS `'ahead', 2` on the reference). H.filtered.x_exp1_RE(t)
  would use data dated t. The learners' data and the realized values stay x_{t|t}
  (`hetlearn.engine.history_db`).
- `history.realtime`: unchanged logic (filter on data to the origin); the 'filtered' history
  is the same with or without it (test 0).
The forecast starts from the smoothed state at the origin, so x_exp1_RE in the first
forecast quarter is the smoothed value (predetermined, test 8e-15).

**Stages.** Supported with `'lagged'` (each covered by `tests/test_re_info.m`): every mode,
both `re_variant` values, both `beliefs.info` values, both `history.re_states`,
`history.realtime`, `history.mode = 'inversion'` (the RE inversion reproduces the lagged
RE-smoothed shocks), `history.learn = false` (f^RE from the same databank), conditions,
`hetlearn.decompose` (IRIS and `'tv'`), densities (fast path = general path),
`hetlearn.evaluate` (a lagged variant gets its own real-time filters: the filter group key
adds `re_info`, the learning set and `re_variant`; default variants keep the PLM-key
grouping), the projection facility and the endogenous gain (model-independent). Blocked:
`policy.mode = 'ramsey'` with `'lagged'` (`hetlearn:options:unsupported` in
`load_options`): the Ramsey plan with predetermined RE expectations, and the anchored
variant under it (an open design question, sec. 13), has not
been derived or tested. Also errors: `'lagged'` with an empty learning set
(`hetlearn:options:value`) and learning variables with leads of 2 or more.

Tests: `tests/test_re_info.m` (T0 options; T1 hand-written IRIS reference
`tests/models/sw07_re_lagged_pinf.model`; T2 Dynare 4.6.1 with `EXPECTATION(-1)(pinf(+1))`,
`tests/models/dynare/`, stored IRFs `tests/reference/re_info_dynare_irfs.mat`; T3 closed
form `tests/models/nkpc/`; T4 n1 = 1 collapse; T5 end-to-end runs and stages; T6 defaults
unchanged).

---------------------------------------------------------------------------------------

## 20. Estimation (`hetlearn.estimate`)

Bayesian estimation of the parameters of a scenario. The equations are in the technical
appendix (section "Estimation"), options and outputs in `docs/USER_GUIDE.md` section 8. This
section fixes what each file does and what must hold between them.

| File | Contract |
|---|---|
| `estimate.m` | The call: searches, Hessian, chains, results. Every piece can run in its own session (`'part'`, `'number'`) and is stored with a key |
| `+estimation/problem.m` | Checks the scenario and the rows of `estimation.params`, loads model and data once, returns the struct `E` |
| `+estimation/posterior.m`, `likelihood.m` | One evaluation: log prior inside the bounds, then the log likelihood. No state between calls |
| `+estimation/prior.m`, `bounds.m` | Densities, distribution functions, quantiles, moments; the map between bounded and unbounded coordinates |
| `+estimation/option_path.m`, `apply.m` | From `'gain.value'` to a place in the option tree, and writing a vector into the tree |
| `+estimation/maximize.m`, `hessian.m`, `metropolis.m`, `diagnostics.m`, `marginal_likelihood.m`, `densities.m` | General tools: they take a function handle or draws and know nothing about models |
| `+estimation/sample.m` | The quarters of the filter and the first one of the likelihood; `problem` and `at_estimates` both ask it |
| `at_estimates.m`, `compare_estimates.m`, `plot_estimates.m` | What uses the results |
| `+engine/kalman_history.m` | The likelihood. `'prepare'` collects names, dates and data once; with `ctx.likelihood` set the recursion skips the record and the databanks; `'constant'` is the filter with one law of motion |
| `+engine/fast_solver.m` | The ALM of a quarter without IRIS |
| `load_model.m` with `'base'`, `+util/read_model.m` | A new parameter vector for a model that is already loaded |
| `+util/save_mat.m` | Writes a piece under another name and renames it; a file that a synchronized folder holds for a moment is tried again for half a minute |

**One likelihood.** The likelihood is the recursion of `history.mode = 'kalman'` (technical
appendix, "The Kalman history"), not a copy of it: the learning step, the shares and the
projection facility are the functions every other run calls. At any parameter vector the log
likelihood equals `res.kalman.loglik` of a fresh `hetlearn.run` with the same sample (test
E9, E13, E20: below 1e-7; found: 1e-12). `at_estimates` gives a run that sample through
`history.start` and `beliefs.init.date`. An estimation therefore needs no code of its own for a new
gain rule, PLM, agent type or transform.

**A new parameter vector.** `hetlearn.load_model(spec, opts, 'base', info)` repeats what
depends on numbers: assign, anchored coefficients, solve. It leaves out what does not:
generating and checking the model file, reading it (`read_model` keeps parsed models by file,
switches and MD5), and the comparisons between model versions. `opts` may differ from the
options of `info` in numbers only: `param_values`, transform values, gains, shares, switching.

**The ALM of a quarter.** `fast_solver('setup')` finds which entries of IRIS's first-order
system change with the beliefs and shares and their polynomials (degree 2 or less), and
compares them with the system at three other points. `'values'` compares every entry of the
system at another point at every parameter vector. An estimated transform changes the
polynomials; `likelihood` then calls `'setup'` again. A model that does not pass at the start
values is solved by IRIS in every quarter, and `estimate`
prints why. Without a unique stable solution from the fast solver, `facility` calls IRIS and
follows its verdict. The state space is the one of `sspace(m, 'triangular', false)` to
rounding (test E10: below 1e-9; found: 1e-13).

**Signature.** `likelihood` returns the quarters in which the projection facility acted, as
text. The likelihood is smooth in the parameters only while this text stays the same.
`maximize` and `hessian` compare it between points and treat a change as a jump: no
difference quotient is taken across one if it can be avoided, and `est.hessian.jumps` names
the parameters where it could not.

**Mode at a jump.** With learning the mode is often at the edge of a jump, because the density
still rises toward the point where the facility starts or stops acting. Both learning
estimations of ijcb3 end at such a point. Central differences across the edge measure the drop,
and steps small enough to stay on one side do not exist. `hessian` therefore moves away from the
edge by a quarter of a step in every parameter along which the density jumps (`.center`, `.at_jump`)
and takes the differences there with quarter steps. If the edge is close to a plane, all points
are then on the side of the mode. The matrix is good enough for the first proposals of the
sampler. `estimate` gives no Laplace approximation, because a density that is cut off at its
maximum is far from normal.

**Keys.** `E.key` is the MD5 hash of the options that enter the likelihood, the model file's
hash, the values of the parameter function, the data and quarters, the names, bounds and
priors, and a version number of the likelihood ("likelihood 1"), to be raised when a change
of the code changes its value. `E.data_key` covers data, quarters and presample only;
`compare_estimates` requires it to be equal. Each file of `estimation/` holds a key, and is ignored
when it differs: `E.key` with the start values for a search, with the mode for the Hessian, and with
the mode and the settings of the sampler for a chain. A search also keeps its tolerance, and goes on
when it is called with a smaller one.

**Not positive definite.** `hessian` returns the matrix as it is. `estimate` then gives no
Laplace approximation and refuses to start chains. There is no option that changes the matrix.

**Search method.** The quasi-Newton search is written for this toolbox. A published routine
(Sims's `csminwel`) stops at the jumps of the projection facility: next to a jump the gradient
points into it, and every step is cut. `maximize` measures the tangent plane of the jump and
moves within it. On quadratics cut by a plane or a sphere, with 4 to 16 parameters, it ends
within 0.011 of the known maximum.

Tests: `tests/test_estimation.m` (parts `'tools'`, `'toy'`, `'estimate'`, `'packages'`; list in
its help text). E18 and E19 compare with published results: the log posterior density of the An
and Schorfheide (2007) model at the 250 draws stored by Herbst and Schorfheide (2016), and
their posterior mode.

## 21. Learning rules, heuristics, Bayesian weights and level-k agents

Six expectation rules use the machinery of sections 4 and 5 with options of their own: sample
autocorrelation learning (`beliefs.update = 'sac'`), Kalman-filter learning (`'kf'`), social learning (`'social'`), rules with
their own past forecasts or a learned mean (terms `self{-k}` and `mean`, with
`switching.inertia` and `switching.performance = 'score'`: the four heuristics), Bayesian weights
(`switching.rule = 'bayes'`) and level-k agents (type kind `'level'`). Equations, options and
limits are in the user guide (4.3, 7.1, 7.2) and the technical appendix. This section says where they enter
the engine.

Two rules hold for all of them. Every option is off by default, and a run without them goes through
the same statements as before (`test_br_regression`: stored results to 1e-9). None of them has a
stage of its own: they act through the state `S`, `hetlearn.engine.update_learning` and the
parameters of the model, so history, forecast, density draws, evaluation and estimation need no
code for a single rule (`hetlearn.decompose` computes the coefficients of the levels from the recorded beliefs,
`levels('at')`). Level types, `'bayes'`, inertia and scores need the N-type path (`ctx.nt`); `'sac'`,
`'kf'` and `'social'` work on both paths.

**State.** Fields beyond those of sections 4 and 5:

| Field | Holds | Set | Moved |
|---|---|---|---|
| `S.kf.<type>` | state of the Kalman filter: beta_0, rho, P, V, Sigma, rows of every equation (`S.kf.BR` with two types) | `start_beliefs` | `update_learning` |
| `S.social.<type>` | state of social learning, by equation: the regression that ranks the agents (`M`, `r` = M b), the news (`L`), the covariance matrix across agents (`V`), the coefficients of simulated agents (`pop`); the number of quarters `n` (`S.social.BR` with two types) | `start_beliefs` | `update_learning` |
| `S.fh.<x>.<type>` | the last forecasts of a rule with `self{-k}`, newest first, before the transforms | empty | `ntypes('store')` |
| `S.fh0.<x>.<type>` | rules with both `self{-k}` and `mean`: what the initial mean belief adds to their past forecasts in the RE databank | `start_beliefs` | never |
| `S.V{g}` | scale matrices and degrees of freedom of the error densities; `S.U{g}` then holds log weights | `ntypes('init')` | `update_learning` |
| `S.levels.<type>.<x>` | coefficients of a level's forecast, `[k; C']` over `nt.levels(c).states` | `start_beliefs` | `levels('compute')` |
| `S.prev` | the beliefs in force in t: `.phi`, `.R` and, where they exist, `.kf`, `.social`, `.levels` | | start of step (3) |

**Order in `update_learning`** at the end of quarter t: (1) errors of the forecasts made in t-1, then
fitness (squared errors or scores, logit, inertia) or log densities and weights; (2) the forecasts
made in t are stored; (3) `S.prev`, then the candidates for the new beliefs type by type, by least squares or
`hetlearn.rls.sac` one equation at a time with the type's own gain, by `hetlearn.rls.kf` or `hetlearn.rls.social` for all equations of
the type together; the PLM blocks of the projection facility; the forecasts of the levels from the new
beliefs of their level 0; the ALM check; (4) the gain rules. Whatever goes back to earlier beliefs copies
every field of `S.prev`, so the state of the filter, the agents of social learning and the coefficients of the levels always belong to the
beliefs in force.

**Sample autocorrelation.** The state is kept in the usual fields, phi = [a (1 - b); b] and
R = [1 a; a a^2 + v]. Forecasts, companion roots, records and the solver for learning equilibria
therefore need no change.

**Kalman filter.** Its moments are joint over the equations of a type (`hetlearn.init.joint_moments`), unlike
those of `re_moments`, and come from the economy or the sample behind beta_0; with `init.method =
'equilibrium'` from the model solved at the equilibrium. `S.R.<target>` is the block of P that
belongs to the equation, for the records only. There is one P per type, so a refused PLM block refuses the update of the whole
type. A quarter without data still moves the beliefs toward beta_0, and P grows.

**Social learning.** `S.phi` holds the average coefficients and `S.R.<target>` their covariance matrix across agents, for the
records only. No past errors are stored: up to a constant the discounted sum of squared errors is a quadratic form around the coefficients b of a
regression with the constant gain 1 - memory, which starts at phi_0 and R_0. The state has its second moments `M` and `r` = M b. The news
has the covariance matrix size^2*inv(R_0)/k; `start_beliefs` (`news_size`) puts the size into units of the model with the moments
behind the initial beliefs. The disagreement starts where news and copying balance.

The step has two versions. `agents = Inf` (default) moves the average and the covariance matrix by the moments of the better one of two
normal draws: closed form for one coefficient, one-dimensional integrals for several (technical appendix). It draws no random numbers and is
smooth in the parameters. A finite number simulates the agents, with random numbers from the seed, the quarter count `n` and the
equation, so runs with the same options share the news. With rare news simulated agents disagree less than the formula says, because their
beliefs are not normal.

The equations of a type are separate, unlike those of the filter. When a PLM block is refused, `hetlearn.rls.social('keep', ...)`
restores the beliefs of all agents about its variables, and the others move on. The revert of the ALM check copies
`S.prev.social` as a whole, except that the quarter count `n` goes on: the agents do not get the same news twice. A quarter with missing data leaves the beliefs of the equation as they are.

**Own past forecasts.** In the model file `self{-k}` is a lag of `x_exp1_<type>`. The engine computes the
same value from `S.fh` and compares the two in every forecast quarter (1e-9,
`hetlearn:engine:timing`). `ntypes('seed')` writes the forecasts made in the history into the databank
of the forecast. In the first quarter of a run the value comes from the databank of the RE filter, in which the
rule runs from the first quarter on. All beliefs are zero there. For a rule with the coefficients cm on `mean` and c_k on
`self{-k}`, the initial mean belief a would have raised every past forecast by cm*a/(1 - sum c_k): this is `S.fh0`. The
Kalman history needs no correction, because its filter runs the rule with the belief.

**Bayesian weights.** `S.U{g}` holds log weights after forgetting, so the weights in force in t+1 are their
exponentials. An initial weight of 0 is -Inf and stays there. The error variance starts at the
mean squared error matrix of the RE forecasts (`fmse`, two quarters ahead with information up to t-1).

**Level-k agents.** For a chain of levels on one level 0 (`info.nt.levels`), the generator gives the forecast of every level
the equation `x_exp1_<type> = lev<type>_x__const + sum_j lev<type>_x__<s_j>*s_j`. The states s_j are those of
the original model and the lags that the forecasts of level 0 use (`meta.levels`). The economies of the
levels need no model files: economy 0 is the run's own model with share 1 on level 0, economy j
the same model with share 1 on the highest level type of the chain, whose parameters hold the coefficients of level j. Its
first-order solution gives the coefficients of level j + 1. There is one solution per level and quarter, by
`fast_solver` (set up once, `ctx.nt.level_fast`; an estimation uses its own) and by IRIS where that
one finds no unique stable solution. They are skipped when the beliefs of level 0 have not moved. A coefficient above
1e-9 on a state that the equation does not have stops the run (`hetlearn:engine:levels`). Without a
solution every field goes back to `S.prev` (event `projection_level`).
A learned PLM without a check of its roots could make economy 0 explosive by itself; `load_options` therefore asks for facility
`'plm_alm'` when level 0 learns. This holds for `'sac'` as well. Its slope is bounded by the largest
(1 - g_{s-1}) sqrt(g_s/(g_{s-1} (1 - g_s))) over the quarters s (Cauchy-Schwarz on the weighted sums behind b): sqrt(1 - g)
for a constant gain, below one for a decreasing one, possibly above one for a gain that rises quickly. But the bound holds only once
the initial beliefs have lost their weight; before, data far from the initial mean can push the slope above one
(`test_learning_rules` L3).

**Own options of a type.** What a type sets itself goes before everything it inherits (`agent_types('plm', ...)`,
`agent_types('gain', ...)`): a `default` of its own PLM drops an inherited `by_var` and `var`, a `value` of its own gain an inherited
`by_var` and `koz.gamma0`.

**Start.** `hetlearn.engine.start_beliefs` runs once phi_0 and R_0 are known: sample moments for `'sac'`, P_1, V and Sigma for
`'kf'`, the news and the disagreement for `'social'`, then the levels, then `S.fh0`. `state_init` calls it, and `kalman_history` again when learning starts from
`'presample'` beliefs; the first call then only sets the coefficients of the levels to zero, because no agent uses the beliefs
before. `hetlearn.init.equilibrium` computes the coefficients of the levels at every trial vector.

**Model files.** Rules with `self{-k}` or `mean` and level types have generator version 9. All other
files keep their version, so stored ones are not written again.

**Estimation.** `likelihood` starts from new initial beliefs at every parameter vector, which gives the filter's matrices, the size of the news, the
first error variances and the coefficients of the levels their values there. `projection_level` enters the
signature of section 20 like the other events of the facility. Numbers in `beliefs.kf`, `beliefs.social` and `switching.bayes` can be
estimated (`hetlearn.estimation.option_path`). Social learning needs `agents = Inf` there: with simulated agents the likelihood jumps
when other agents win the comparisons (warning `hetlearn:estimate:agents`). With `Inf` only probability*size^2 matters, so
one of the two can be estimated.

**Forecasts of the types in the Kalman history.** `res.kalman.ftypes_model_maxdiff` compares each type's forecast from the agents' real-time
data with the one in the filter's state. The two agree to rounding for a forecast that uses data of one date. With
more lags they differ after quarters without data, because the filter revises the missing quarter when
later data arrive, while the agents keep what they saw. A rule with `self{-k}` also has a small difference in the first quarters of
learning, since its forecasts before `beliefs.init.date` come from the RE history.

Tests: `test_learning_rules`, `test_heuristics`, `test_level_types` and `test_social` (lists in their help texts). Every
rule is compared with an independent calculation in the test and with published results, apart from the
Kalman filter, for which no published number can be computed without the authors' files.
