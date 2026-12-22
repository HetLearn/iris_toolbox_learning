# Application 1: forecast from the 2022Q2 inflation peak

US inflation, measured by the GDP deflator, peaked in 2022Q2 at 8.9% annualized. Suppose no
further shocks had hit the economy from that quarter on. How fast would inflation have come down
if every agent had rational expectations (RE), and how fast if part of the population learned from
past inflation instead?
{ .lead }

With learners, the disinflation is much slower. The learners' forecasting rule was estimated on data
that end with the surge, so at the peak it treats high inflation as persistent. Their forecasts feed
into prices, inflation stays high, and the forecasts turn out well enough that more agents adopt the
rule. The two paths below start from the same quarter and differ only in how inflation expectations
are formed.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 1.** Inflation from the 2022Q2 peak without further shocks</figcaption>
<div class="hl-chart" data-chart="app1" data-panels="inflation" data-columns="1"></div>
<p class="hl-figure__note" markdown>The forecasts start in 2022Q3 (shaded). The data have a gap in 2020Q1-2020Q3, which are treated as missing.</p>
</figure>

Average inflation over 2022Q3-2026Q2 is 3.45% with learners and 2.59% under rational expectations.
The gap is widest in 2023Q1, at about three and a half percentage points. It closes during 2024, and
from 2024Q4 inflation in the learning economy runs below the RE path.

The rest of the page is the main tutorial of the toolbox. It follows this forecast from the scenario
files to the output files, then reads the results in full and changes the assumptions one at a time.

## 1. The model and the data

The model package is `models/sw07/`: the Smets and Wouters (2007) model (SW07), log-linear,
seven shocks, seven US observables (output, consumption and investment growth, real wage
growth, hours, inflation, the federal funds rate). The project baseline uses the published SW07
posterior mode for 1966Q1-2004Q4 (`models/sw07/sw07_params_original.m`). The database runs
from 1965Q1 to 2026Q2 (FRED vintage 2026-09-29); every observable is treated as missing in the
COVID-19 quarters (2020Q1-2020Q3), so the Kalman filter skips them.

SW07 has twelve forward-looking variables. In Application 1 only inflation, `pinf`, has
heterogeneous expectations; every other expectation stays rational.

## 2. Expectations in the learning economy

In the learning economy every one-step expectation of inflation is a weighted average of two
forecasts, the RE agents' and the learners', with weights equal to the population shares. The
shares in force in quarter t are those computed at the end of t-1
([Expectations](../options/expectations.md#what-the-toolbox-does-with-the-model),
[Timing and information](../options/timing.md#the-order-of-events-in-quarter-t)).

**RE agents** are anchored and see data up to t-1. Their forecast is that of the pure-RE model
in which inflation expectations are formed with data up to t-1, evaluated at the current state
([RE agents](../options/re-agents.md)).

**Learners** believe inflation follows an AR(1) with a constant, their perceived law of motion
(PLM). They also see data up to t-1, so they iterate the PLM two steps ahead
([Perceived laws of motion](../options/plm.md#how-a-plm-forecasts)). After inflation in t is
observed they update the two coefficients by recursive least squares
([Gains](../options/gains.md)). The code's suffix for the learners is BR, for bounded
rationality.

**The gain** of that update is endogenous (Kostyshyna, Özden and Zhang 2024, eq. 9). It starts
at 0.05, rises when the learners' errors keep the same sign, falls when they alternate, and
stays inside [0.001, 0.25] ([Gains](../options/gains.md#the-endogenous-gain)).

**Shares** follow the discrete choice of Özden (2025, eqs. 14-15). Each type's fitness is a
discounted sum of its past squared forecast errors, in percent per quarter, with memory 0.8;
the learners' share is a logit in the two fitness values with intensity of choice 2
([Shares and switching](../options/switching.md#the-rule)).

**Stability.** Each quarter the model with the new beliefs and shares, the actual law of
motion (ALM), is solved. If it has no stable solution, the projection facility puts the
beliefs back to their values before the update (`projection.facility = 'alm'`;
[Projection facility](../options/projection-facility.md)). In Application 1 this never
happens.

## 3. The baseline settings

The settings above are the project baseline, set once in `config/master_options.m` so that
every scenario of the project inherits them:

```matlab
% config/master_options.m (excerpt)
o.model_params = 'sw07_params_original';   % published SW07 (2007) mode
o.gain.rule = 'koz';                       % endogenous gain, Kostyshyna, Ozden and Zhang (2024)
o.gain.value = 0.05;                       % start gain
o.switching.intensity = 2;                 % chi
o.switching.memory = 0.8;                  % omega
o.shares.init_n2 = 0.5;                    % initial share of learners
o.beliefs.plm.default = 'ar1';             % AR(1) PLM with constant
o.beliefs.info = 'lagged';                 % learners see data up to t-1
o.expectations.re_info = 'lagged';         % RE agents: E_{t-1} x_{t+1}
o.expectations.re_variant = 'anchored';    % RE agents use the pure-RE forecast
o.history.re_states = 'filtered';          % history from the one-sided RE filter
o.projection.facility = 'alm';             % facility on the actual law of motion
```

These values differ from the toolbox defaults in `hetlearn.defaults()` (constant gain 0.0585,
intensity of choice 0.51, memory 0.6, period-t RE information, smoothed history, facility
`'plm_alm'`). A new project starts from the defaults and sets its own baseline in its
`config/master_options.m`.

## 4. The scenario files

Every SW07 scenario descends from one parent, `scenarios/sw07/base/sw07_re.m`. It sets the
model, finds the inflation peak and fixes the horizon. It also lists every other option as a
commented line, so it doubles as a template:

```matlab
function cfg = sw07_re()
cfg = struct();
cfg.id = 'sw07_re';
cfg.title = 'Forecast from the 2022Q2 inflation peak, rational expectations';
cfg.model = 'sw07';                           % model package models/sw07/

% forecast origin: the quarter of peak inflation in 2020Q1-2024Q4
spec = hetlearn.load_spec(cfg.model);
db = hetlearn.load_database(spec);
origin = hetlearn.find_peak(db, 'pinfobs', qq(2020, 1), qq(2024, 4));
assert(hetlearn.util.date_eq(origin, qq(2022, 2)), ...
    'sw07_re: expected the inflation peak in 2022Q2, found %s.', char(dat2str(origin)));
cfg.forecast.origin = origin;                 % last quarter of data used
cfg.forecast.horizon = 16;                    % quarters: 2022Q3-2026Q2

cfg.expectations.mode = 'rational';           % every agent RE
cfg.expectations.variables = {'pinf'};        % inflation has the RE/BR block
% ... every other option, commented, at its inherited value
end
```

In mode `'rational'` the inflation block is in the model with an RE share of 1, so the run is
the RE model (with t-1 information for inflation, from the baseline). Beliefs and shares are
still tracked as diagnostics.

The learning parent switches the shares on:

```matlab
function cfg = sw07_learn()
cfg = sw07_re();
cfg.id = 'sw07_learn';
cfg.expectations.mode = 'switching';
cfg.compare_with = {'sw07_re'};
end
```

Application 1 is these two scenarios under their own names
(`scenarios/sw07/app1_peak/`):

```matlab
function cfg = a1_re()
cfg = sw07_re();
cfg.id = 'a1_re';
cfg.title = 'App 1: forecast from the 2022Q2 peak, rational expectations';
end

function cfg = a1_learn()
cfg = sw07_learn();
cfg.id = 'a1_learn';
cfg.title = 'App 1: forecast from the 2022Q2 peak, learning on inflation';
cfg.compare_with = {'a1_re'};                 % writes compare_a1_re.csv
end
```

`a1_learn` is the parent of every learning scenario in the other applications and the model
variants, so a change here reaches all of them.

## 5. Run

```matlab
setup_paths
run_applications('app1')         % a1_re, then a1_learn; one row each in results/run_log.csv
```

or, without the runner:

```matlab
res_re = hetlearn.run(a1_re());
res    = hetlearn.run(a1_learn());
```

A failing run under `run_applications` is printed and logged, and the next one runs.

## 6. What happens inside a run

`hetlearn.run(cfg)` goes through these stages:

| Stage | Function | What it does in Application 1 |
|---|---|---|
| Options | `hetlearn.load_options` | Merges the defaults, `config/master_options.m` and `cfg` ([order](../options/index.md#how-options-reach-a-run)), checks every name and value |
| Package | `hetlearn.load_spec` | Reads `models/sw07/model_spec.m` |
| Model | `hetlearn.load_model` | Writes the extended model `models/sw07/generated/sw07_ext_ar1_relag.model` (once): every `pinf{+1}` becomes the mixed expectation of section 2. Checks that with RE shares of 1 it reproduces the original model (collapse test), computes the anchored-RE coefficients, solves |
| RE filter | `hetlearn.re_filter` | Kalman filter and smoother of the RE model over 1965Q1-2026Q2, cached in `generated/refilter_*.mat` |
| History | `hetlearn.engine.history` | Initial beliefs at 1966Q1 from the RE model's moments, initial share 0.5. Each quarter to 2022Q2: RE forecast and the learners' data from the one-sided RE filter, forecast errors, fitness and shares, the gain, the recursive least-squares update, the ALM check |
| Forecast | `hetlearn.engine.forecast` | From the smoothed 2022Q2 state, 16 quarters with zero shocks. Each quarter: the model with the current beliefs and shares is solved and simulated one quarter, then beliefs, gain and shares update on the simulated outcome |
| Save | `hetlearn.engine.save_results` | Writes `results/a1_learn/` |

The engine asserts each quarter that the learners' forecast inside the model equals their
PLM forecast with the beliefs of the end of t-1 on their information set.

## 7. The outputs

`results/a1_learn/` holds:

| File | Content |
|---|---|
| `results.mat` | `res`: `.cfg` (merged options), `.paths` (every variable and shock, 1965Q1-2026Q2: RE-smoothed history, then the forecast), `.learning`, `.events`, `.state`, `.dates`, `.meta`, `.loss` |
| `observables.csv` | The seven observables, history and forecast, model units |
| `paths.csv` | Every transition variable over the forecast horizon |
| `learning.csv` | Long format: date, variable, field, value |
| `events.csv` | Projection-facility and other events (empty for this run) |
| `compare_a1_re.csv` | Observables of `a1_learn` minus `a1_re` over the horizon |
| `loss.csv` | Discounted policy loss with the default weights (SW07 has a policy section) |

The learning fields of `res.learning.pinf`: `alpha_pinf`, `beta_pinf` (beliefs),
`R_alpha_pinf`, `R_beta_pinf` (diagonal of the moment matrix), `gain`, `gain_R`, `n1`, `n2`
(shares computed at the end of each quarter), `n1_model` (RE share in force in the model),
`zetaRE`, `zetaBR` (fitness), `FE_RE`, `FE_BR` (squared errors), `fRE`, `fBR` (forecasts).

```matlab
L = res.learning.pinf;
L.beta_pinf(qq(2022, 2))     % 1.0608
L.alpha_pinf(qq(2022, 2))    % 0.0827
L.gain(qq(2022, 2))          % 0.0499
L.n2(qq(2022, 2))            % 0.5907
res.events                   % empty table: the facility never acted
```

## 8. Results

Inflation is the variable with learners, but the whole economy responds. The central bank follows its
Taylor rule, so higher inflation brings a higher policy rate, and a higher rate slows output. Figure 2
shows these two responses together with the learners' share, which drives the difference between the
two economies.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 2.** Policy rate, output growth and the learners' share</figcaption>
<div class="hl-chart" data-chart="app1" data-panels="rate growth share"></div>
<p class="hl-figure__note" markdown>The share is computed at the end of each quarter and enters the model in the next one. After 2022Q2 it is the share along the zero-shock forecast.</p>
</figure>

The policy rate peaks near 7% in 2023, well above the RE path, and output growth is lower for
about two years. The share rises until early 2023 because the learners' forecasts do well while inflation
stays high. Once inflation falls faster than an AR(1) predicts, their errors grow, and with no new
shocks the share drifts back toward one half
([Shares and switching](../options/switching.md#with-zero-future-shocks)).

The table gives the averages behind the figures. Inflation and the growth rates are quarter on
quarter, annualized, in percent; the policy rate is in percent a year; the gap is learning minus RE in
percentage points (pp).

<div class="numbers" markdown>

| | Data | RE | Learning | Gap |
|---|---:|---:|---:|---:|
| **First year, 2022Q3-2023Q2** | | | | |
| Inflation | 3.50 | 4.54 | 7.73 | +3.20 |
| Policy rate | 3.84 | 3.93 | 5.53 | +1.59 |
| Output growth | 1.65 | 3.57 | 1.86 | −1.70 |
| Consumption growth | 1.38 | 2.10 | 0.86 | −1.24 |
| **Four years, 2022Q3-2026Q2** | | | | |
| Inflation | 3.21 | 2.59 | 3.45 | +0.86 |
| Policy rate | 4.41 | 4.53 | 5.42 | +0.88 |
| Output growth | 1.44 | 3.69 | 3.39 | −0.29 |
| Consumption growth | 1.42 | 2.27 | 1.96 | −0.31 |

</div>

Realized inflation averaged 3.21%, between the two forecasts. In the first year it fell faster than
either economy predicts, and much faster than the learners' AR(1) does. The learners of the model run on
the actual data therefore lost share quickly after the peak, as the next section shows.

## 9. The learners over the history

The learners' beliefs and share at the forecast origin are the product of learning over
1966Q1-2022Q2. The scenario `a6_smooth_learn` is `a1_learn` with the origin moved to 2026Q2, so it
continues the same history on the data. Figure 3 compares it with the zero-shock forecast. Two features
matter for the application: the learners' share when the forecast starts, and how persistent they
believe inflation to be.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 3.** The learners' share and perceived persistence, 1966Q1-2026Q2</figcaption>
<div class="hl-chart" data-chart="history"></div>
<p class="hl-figure__note" markdown>Perceived persistence is the AR(1) coefficient of the learners' inflation rule. At a value of one or more, they expect a deviation of inflation never to die out.</p>
</figure>

The share moves around one half for most of the sample. It fell in 2021, when the first surge in
inflation surprised the learners more than the RE agents, and recovered as inflation stayed high, to
0.591 at the origin. On the actual data it then dropped to 0.229 in 2022Q4, because inflation came down
faster than an AR(1) would have it.

Perceived persistence is high from the mid-1970s to the early 2000s, falls to about 0.3 in the late
2010s, when inflation was low and stable, and jumps with the surge of 2021-2022. It is at or above one
in only three quarters: 1974Q3, 2022Q1 and 2022Q2. The forecast therefore starts at the
highest value of the whole sample, 1.061, and this is why the learners extrapolate the peak.

<div class="numbers" markdown>

| Statistic, 1966Q1-2022Q2 | Learners' share | Perceived persistence |
|---|---:|---:|
| Mean | 0.528 | 0.747 |
| Minimum | 0.303 (1975Q2) | 0.274 (2017Q3) |
| Maximum | 0.718 (2013Q3) | 1.061 (2022Q2) |

</div>

## 10. Plotting from the result struct

The figures on this page are drawn from the summary tables. A new run can be plotted straight from
`res`:

```matlab
spec = hetlearn.load_spec('sw07');
db = hetlearn.load_database(spec);           % the data, with the 2020 gap
rng = qq(2018, 1):qq(2026, 2);

figure
subplot(2, 1, 1); hold on
plot(rng, 4*db.pinfobs, 'k.-')               % data
plot(rng, 4*res_re.paths.pinfobs, '--')      % RE benchmark
plot(rng, 4*res.paths.pinfobs)               % learning economy
title('Inflation, % q/q annualized'); legend('data', 'RE', 'learning')

subplot(2, 1, 2)
plot(rng, res.learning.pinf.n2)
title('Learners'' share, end of quarter')
```

## 11. Changing the assumptions

Each block below is a complete experiment; the last line compares them with `a1_learn`.

```matlab
% Intensity of choice
cfg = a1_learn(); cfg.id = 'a1_chi051'; cfg.switching.intensity = 0.51;
hetlearn.run(cfg);

% Memory of the fitness measure
cfg = a1_learn(); cfg.id = 'a1_mem06'; cfg.switching.memory = 0.6;
hetlearn.run(cfg);

% Constant gain instead of the endogenous gain (model variant 4, v4_const)
cfg = a1_learn(); cfg.id = 'a1_const'; cfg.gain.rule = 'constant'; cfg.gain.value = 0.05;
hetlearn.run(cfg);

% Learners see period-t data (Ozden 2025, eq. 12)
cfg = a1_learn(); cfg.id = 'a1_info_t'; cfg.beliefs.info = 'current';
hetlearn.run(cfg);

% AR(2) learners (model variant 2, v2_ar2)
cfg = a1_learn(); cfg.id = 'a1_ar2'; cfg.beliefs.plm.default = 'ar2';
hetlearn.run(cfg);

T = hetlearn.compare({'a1_learn', 'a1_chi051', 'a1_mem06', 'a1_const', 'a1_info_t', 'a1_ar2'}, {'pinfobs'});
```

The project keeps a set of such variants as saved scenarios. Figure 4 shows how far each one moves
average inflation away from the baseline. The dashed lines mark the baseline and the economy in which
every agent is rational.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 4.** Average inflation when one assumption of Application 1 changes</figcaption>
<div class="hl-chart" data-chart="variants"></div>
<p class="hl-figure__note" markdown>Average over 2022Q3-2026Q2. Each row changes only what its label says.</p>
</figure>

Settings of the gain and of the switching rule move the result by a few tenths of a point. Two choices
matter more. The first is the learners' model. When it includes the output gap and the policy rate,
average inflation is close to the RE value, although the path is different: inflation holds up for a few
quarters, then drops below the RE path. The second is who learns what. With learning on all twelve
forward-looking variables the outcome depends on the check that keeps beliefs stable
([Projection facility](../options/projection-facility.md)). With model-consistent RE agents, who take the
learners into account, inflation rises further before it collapses ([RE agents](../options/re-agents.md)).

| Scenario | Change from `a1_learn` | Inflation (%) | Share at origin |
|---|---|---:|---:|
| `a1_re` | every agent rational | 2.59 | |
| `a1_learn` | baseline | 3.45 | 0.591 |
| `v4_const` | `gain.rule = 'constant'`, `gain.value = 0.05` | 3.50 | 0.595 |
| `v4_decreasing` | `gain.rule = 'decreasing'` | 3.12 | 0.618 |
| `v5_chi050` | `switching.intensity = 0.5` | 3.08 | 0.523 |
| `v5_chi225` | `switching.intensity = 2.25` | 3.74 | 0.602 |
| `v5_omega075` | `switching.memory = 0.75` | 3.88 | 0.610 |
| `v5_omega095` | `switching.memory = 0.95` | 3.19 | 0.559 |
| `v2_ar2` | `beliefs.plm.default = 'ar2'` | 3.69 | 0.599 |
| `v2_ar1nc` | `beliefs.plm.default = 'ar1_noconst'` | 3.25 | 0.611 |
| `v2_reg` | inflation regressed on lagged inflation, output gap, rate | 2.56 | 0.601 |
| `v2_var3` | VAR(1) in inflation, output gap, rate | 2.57 | 0.598 |
| `v2_var12` | VAR(1) in the 12 forward-looking variables | 3.19 | 0.611 |
| `v1_mc_learn` | `expectations.re_variant = 'model_consistent'` | 8.14 | 0.591 |
| `v3_all` | `expectations.variables = 'all'` (facility `'alm'`) | 14.50 | 0.698 |
| `v3_all_plm_alm` | the same with facility `'plm_alm'` | 2.72 | 0.694 |

The figure on the page of the [perceived laws of motion](../options/plm.md) draws the inflation paths
under each of the learners' models.

Details for each option: [Perceived laws of motion](../options/plm.md),
[Gains](../options/gains.md), [Shares and switching](../options/switching.md),
[RE agents](../options/re-agents.md), [Projection facility](../options/projection-facility.md).
The checks run on these results and the commands that reproduce them are on the
[Applications](index.md#checks-and-reproduction) page.
