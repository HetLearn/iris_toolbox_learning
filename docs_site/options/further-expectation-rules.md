# Further expectation rules

Beyond the baseline pair of rational expectations (RE) agents and learners, four groups of
options build further expectation rules: more than two types of agents, shares over those
types, other ways to move the shares, and transforms of the expectations as they enter the model.
All are off by default. [Application 7](../applications/app7-rules.md) has thirteen rules from the
bounded-rationality literature, with the code and results of each.

| Options | What they do |
|---|---|
| `expectations.types` | the population of forecasting types |
| `shares.init`, `shares.fixed` | initial or fixed shares by type name |
| `switching.inertia`, `switching.performance`, `switching.rule = 'bayes'` | agents who keep their type, a score as fitness, Bayesian weights in place of the discrete choice |
| `expectations.transforms` | transforms of the expectations as they enter the model |

Five of the thirteen rules need none of these options. Mean-only learners and the experience-based gain use
the [perceived law of motion](plm.md) and [gain](gains.md) options; sample autocorrelation, Kalman-filter
and social learning are [values of `beliefs.update`](gains.md#other-ways-to-update-beliefs). A
scenario that sets none of the four groups runs the two-type code unchanged; the test
`tests/test_br_regression.m` checks that its results do not change (to 1e-9).

## Agent types: `expectations.types`

A cell array of structs, one per type:

| Field | Values | Meaning |
|---|---|---|
| `name` | letters and digits, starting with a letter; required | Suffix of the type's forecast `<x>_exp1_<name>` and of its share `n_<name>_<x>` |
| `kind` | `'re'`, `'plm'`, `'rule'`, `'re_mean'`, `'level'`; required | The RE forecast (only the type named `RE`); a learned perceived law of motion (PLM); a linear rule; the RE forecast plus a learned mean of its own error; [level-k agents](#level-k-agents) |
| `rule` | text, or `struct('expr', <text>, 'params', struct(...))` | `'rule'` only, required: a linear expression in the terms below |
| `plm` | a shorthand such as `'ar2'`, or a struct with fields of `beliefs.plm` | `'plm'` only: the type's own PLM. A shorthand replaces `beliefs.plm`, a struct is merged over it; its `default` also goes before an inherited `by_var` and `var` |
| `update` | `'rls'`, `'sac'` (`'plm'` only), `'kf'`, `'social'`, `'fixed'` | Types that learn: their own [`beliefs.update`](gains.md#other-ways-to-update-beliefs). Types with [social learning](gains.md#social-learning) share the values of `beliefs.social` |
| `gain` | struct with fields of `gain`, e.g. `struct('rule', 'decreasing')` | Types that learn: their own gain options, merged over `gain`; a `value` also goes before an inherited `by_var` and `koz.gamma0` |
| `base` | name of a type | `'level'` only, required: the type that is level 0 |
| `k` | whole number >= 1 | `'level'` only, required: the level |

The types that learn are those of kind `'plm'` and `'re_mean'` and rules with the term `mean`. What a type
does not set itself comes from the global options: `'re'` takes `expectations.re_variant` and `.re_info`;
`'plm'` takes `beliefs.plm`, `beliefs.info`, `beliefs.update` and `gain`; `'rule'` takes `beliefs.info`
and, for a learned mean, `beliefs.update` and `gain`; `'re_mean'` takes the settings of the RE type and,
for its learned mean, `beliefs.update` and `gain`; `'level'` takes `expectations.re_info`. Every type
forecasts every learning variable. The baseline learners are the type named `BR` (bounded rationality) of
kind `'plm'`.

A rule is a linear expression in these terms:

| Term | Meaning |
|---|---|
| `x{-k}` | The variable that is forecast, k quarters back |
| `y{-1}` and the like | Another transition variable of the model, with a lag |
| `self{-k}` | The type's own forecast made k quarters earlier, k >= 1. `self{-1}` gives adaptive expectations |
| `mean` | The mean of the variable that the type learns with its gain; with `gain.rule = 'decreasing'` the average of the data so far |
| numbers, named constants | Constants are the fields of `params` |

In the first quarters of a run there is no earlier forecast. `self{-k}` is then the value that the rule
gives on the RE-filtered history, with the initial belief about the mean. In quarters before the start of that
history it is the last value of the variable known at that time.

```matlab
% Target believers beside RE agents and learners (Application 7)
cfg = a1_learn(); cfg.id = 'my_target_believers';
cfg.expectations.types = {struct('name', 'RE', 'kind', 're'), struct('name', 'BR', 'kind', 'plm'), ...
    struct('name', 'TB', 'kind', 'rule', 'rule', '0')};
cfg.shares.init = struct('RE', 1/3, 'BR', 1/3, 'TB', 1/3);
res = hetlearn.run(cfg, 'save', false);

% Learners with different models side by side: AR(1) by least squares, AR(2) by a Kalman filter
cfg = a1_learn(); cfg.id = 'my_two_learners';
cfg.expectations.types = {struct('name', 'RE', 'kind', 're'), struct('name', 'BR', 'kind', 'plm'), ...
    struct('name', 'KF', 'kind', 'plm', 'plm', 'ar2', 'update', 'kf')};
res = hetlearn.run(cfg, 'save', false);
```

## Level-k agents

An agent of level k forecasts with the law of motion of the economy in which every agent is of level
\(k-1\) (Evans, Gibbs and McGough 2025). Level 0 is another type of the population, named in `base`: a learned
PLM, a rule, the RE type or a `'re_mean'` type.

At the end of every quarter, after level 0 has updated its beliefs, the model is solved with all agents
of level 0. The forecast of \(x_{t+1}\) in this economy is the forecast of level 1. The model is then
solved with all agents of level 1, which gives the forecast of level 2, and so on:

\[
f^{k}_t(x) = E^{(k-1)}_t x_{t+1} = \kappa_k + C_k s_t, \qquad k = 1, 2, \dots,
\]

with \(E^{(k-1)}\) the expectation in the economy of level \(k-1\), \(s_t\) its states, and \(\kappa_k\)
and \(C_k\) the coefficients of its solution. With t-1 information (`expectations.re_info = 'lagged'`) the
states are those of t-1. The coefficients are in force in the next quarter, like the beliefs they come
from. Variables that do not learn keep rational expectations in every one of these economies.

One variable shows what the levels do. If \(x_t = d + b\,E_t x_{t+1}\) plus a shock and level 0 forecasts
the constant \(a\), then

\[
f^{k} = T^k(a), \qquad T(a) = d + b\,a .
\]

With \(|b| < 1\) higher levels come closer to the RE forecast. Otherwise they move away from it, and for
\(b < -1\) they jump from one side of it to the other. Level k also ignores news about events more than k
quarters ahead, so announcements for the distant future have less effect than under rational expectations.

```matlab
% Levels 1 and 2 on a learned mean, beside RE agents
cfg = a1_learn(); cfg.id = 'my_levels';
cfg.expectations.types = {struct('name', 'RE', 'kind', 're'), ...
    struct('name', 'L0', 'kind', 'rule', 'rule', 'mean'), ...
    struct('name', 'L1', 'kind', 'level', 'base', 'L0', 'k', 1), ...
    struct('name', 'L2', 'kind', 'level', 'base', 'L0', 'k', 2)};
res = hetlearn.run(cfg, 'save', false);
```

Things to know:

- Level 0 cannot be a level type itself, nor a rule with `self{-k}`. With the RE type as level 0 every
  level equals RE.
- A learned PLM can be level 0 only under `projection.facility = 'plm_alm'`, because an explosive PLM would
  carry over to every level above it. Beliefs that never change need no facility.
- Level types cannot be combined with `expectations.transforms`.
- An economy of a level can lose its stable solution. The
  [projection facility](projection-facility.md#what-each-value-does) then acts.

## Shares over N types

The baseline discrete choice extends to N types in each share group:

\[
\zeta_{k,t} = \omega\, \zeta_{k,t-1} - (1-\omega) FE_{k,t}, \qquad
n_{k,t} = \delta\, n_{k,t-1} + (1-\delta) \frac{\exp(\chi\, \zeta_{k,t})}{\sum_j \exp(\chi\, \zeta_{j,t})},
\]

with \(\zeta_{k,t}\) the fitness of type k, \(\chi\) = `switching.intensity`,
\(\omega\) = `switching.memory`, \(\delta\) = `switching.inertia` and \(FE_{k,t}\) the squared error of
type k's forecast as it enters the model (after any transform).

| Option | Values (default first) | Meaning |
|---|---|---|
| `shares.init` | `[]`, struct by type name | Initial shares, summing to 1; `[]` = `shares.init_n2` for the RE/BR pair, equal shares otherwise. With `switching.memory` above 0, a type that starts with share 0 keeps it |
| `shares.fixed` | `[]`, struct by type name | Mode `'fixed_shares'`; not together with `shares.fixed_n2` |

**Inertia.** With `switching.inertia` above 0 only the fraction \(1-\delta\) of the agents reconsiders its
type in a quarter. The others keep it whatever its fitness, so shares move more slowly.

**Score.** With `switching.performance = 'score'` the points that participants earn in laboratory
experiments take the place of minus the squared error,

\[
\zeta_{k,t} = \omega\, \zeta_{k,t-1} + (1-\omega) \frac{100}{1 + |e_{k,t}|},
\]

with \(e_{k,t}\) the forecast error; a group with several variables adds up their scores (Assenza, Heemeijer,
Hommes and Massaro 2021). The score depends on the units of the errors in a way that no intensity of choice can
undo, so a published intensity holds for the units it was used with. The scores of the experiments
use errors in annualized percent. Papers that add up the scores instead of averaging them report an
intensity that has to be divided by \(1-\omega\) here.

## Bayesian weights

With `switching.rule = 'bayes'` the types of a share group are treated as statistical models of the
group's variables, and their shares are the probabilities of these models given the data (Evans,
Honkapohja, Sargent and Williams 2013). Each quarter a type gains weight if it found the
observed data more likely than the other types did:

\[
w_{k,t|t} \propto w_{k,t|t-1}\, p_k(e_{k,t}), \qquad
w_{k,t+1|t} \propto \left(w_{k,t|t}\right)^{\lambda},
\]

with \(e_{k,t}\) the forecast errors of type k, \(\lambda\) = `switching.bayes.forgetting` and
\(w_{k,t+1|t}\) the share of type k in the next quarter. The density \(p_k\) is a Student t with \(m_t\)
degrees of freedom and scale matrix \(S_{k,t}/m_t\), which the type's own past errors determine:

\[
S_{k,t+1} = \lambda\left(S_{k,t} + e_{k,t} e_{k,t}'\right), \qquad m_{t+1} = \lambda\,(m_t + 1) .
\]

The weights start at `shares.init` (or `shares.init_n2`), \(m\) at `switching.bayes.prior_obs`, and \(S\) at
\(m\) times the covariance matrix of the errors of RE forecasts, for every type.

| Option | Default | Meaning |
|---|---|---|
| `switching.bayes.forgetting` | `1` | In (0, 1]. 1 is Bayes' rule; below 1 an error that is j quarters old counts with weight \(\lambda^j\) (dynamic model averaging, Raftery, Kárný and Ettler 2010) |
| `switching.bayes.prior_obs` | `10` | Above 0. Quarters of data that the initial variance of the errors counts for |

```matlab
% AR(1) and AR(2) learners averaged by Bayes' rule, with some forgetting
cfg = a1_learn(); cfg.id = 'my_bma';
cfg.expectations.types = {struct('name', 'A1', 'kind', 'plm', 'plm', 'ar1'), ...
    struct('name', 'A2', 'kind', 'plm', 'plm', 'ar2')};
cfg.switching.rule = 'bayes';
cfg.switching.bayes.forgetting = 0.99;
cfg.projection.facility = 'plm_alm';
res = hetlearn.run(cfg, 'save', false);
```

Things to know:

- The weights need `expectations.mode = 'switching'`. Intensity, memory, inertia and performance are not
  read.
- Without forgetting the best type ends up with all the weight in a long sample and keeps it. When
  forecasts feed back strongly into outcomes, which type wins can depend on the path.
- With data up to t-1 the forecasts look two quarters ahead. Consecutive errors then overlap, and the
  product of the densities is not an exact likelihood.
- One share for several variables needs an invertible covariance matrix of their errors
  (`hetlearn:switching:bayesStart` otherwise); `shares.structure = 'per_variable'` avoids this.

## Forecast transforms: `expectations.transforms`

One struct per transform, applied to the one-step expectations as they enter the model:

| `kind` | Expectation of a base forecast \(f\) | `value` (identity) |
|---|---|---|
| `'multiplier'` | \(m^h f\), with \(h = 2\) for a forecast made on t-1 information, else 1 | \(m\) (1) |
| `'diagnostic'` | \((1+\theta) f - \theta f^{ref}\), \(f^{ref}\) = the same forecast made one quarter earlier | \(\theta\) (0) |
| `'myopia_anchoring'` | \(\omega_f f + b\, x_{t-1}\) | `[omega_f b]` (`[1 0]`) |

| Field | Values | Meaning |
|---|---|---|
| `types` | `'all'` or type names | Which types' forecasts are transformed; `'all'` also covers the model-consistent expectations outside the learning set |
| `scope` | `'learning'` (default), `'all'`, or a cellstr of variables and `'x@<label>'` entries | Which expectations; `'x@<label>'` acts in one equation only, named by its exact label in the model file |
| `exclude` | cellstr | Variables taken out of the scope |

The values are model parameters, so one generated file serves every value.

```matlab
% Cognitive discounting of both types' inflation expectations, m = 0.94,
% outside the flexible-price block of the Smets-Wouters model
FLEX = {'invef', 'pkf', 'rkf', 'cf', 'labf'};
cfg = a1_learn(); cfg.id = 'my_cd';
cfg.expectations.transforms = struct('kind', 'multiplier', 'types', 'all', ...
    'value', 0.94, 'scope', 'learning', 'exclude', {FLEX});
res = hetlearn.run(cfg, 'save', false);
```

A diagnostic transform must be the first transform on its expectation and acts on RE types and
model-consistent expectations only. With period-t RE information the anchored reference is not
built: keep `expectations.re_info = 'lagged'` (the baseline) or use
`re_variant = 'model_consistent'`.

## Where the rules can be used

The limits below hold for every option of this page, also when the population is the default pair of RE
agents and learners.

| Stage | With an option of this page |
|---|---|
| History, `history.mode = 're_smoother'` or `'kalman'` | supported |
| Forecast and scenario stage, conditions, shocks | supported |
| Density forecasts | supported (each draw re-runs the forecast) |
| `hetlearn.evaluate` | supported |
| `hetlearn.decompose` | supported, except for results of `history.mode = 'kalman'` |
| History, `history.mode = 'inversion'` | not supported (`hetlearn:options:unsupported`) |
| Ramsey policy | not supported (`hetlearn:options:unsupported`) |
| `hetlearn.estimate` | supported; the numbers that can be estimated are on the [Estimation](estimation.md#an-estimation-scenario) page |

`beliefs.update = 'sac'`, `'kf'` and `'social'` with the two default types work in every stage.

## Outputs

| Output | Content |
|---|---|
| `res.learning.<x>` | for each type k: `n_<k>` (share at the end of the quarter), `n_model_<k>` (share in the model), `U_<k>` (fitness \(\zeta_k\); with Bayesian weights the log weight), `FE_<k>` (squared error), `f_<k>` (forecast as it enters the model), `fb_<k>` (before transforms, with transforms only) |
| `res.learning.<target>__<k>` | beliefs, gain and moments of each learning type, e.g. `res.learning.pinf__BR.alpha_pinf__BR`, `res.learning.pinf_feRE__IO.alpha_pinf_feRE__IO`; the learned mean of a rule is `alpha_<x>__<k>`. Level types have none |
| `res.paths.<x>_exp1_<k>` | each type's forecasts |
| `res.events` | level types add the event `projection_level` ([Projection facility](projection-facility.md#reading-the-events)) |
| `res.meta.types`, `res.meta.model_values` | the resolved types and the transform values |

The generated model of a run with types or transforms is
`models/<name>/generated/<name>_ext_n<hash>.model`.

## Further reading

- `docs/USER_GUIDE.md`, section 7: every option of this page with its checks, and the equations of the
  types, shares and transforms.
- [Technical appendix](../reference/technical-appendix.md): the formulas and timing of least-squares, sample
  autocorrelation, Kalman-filter and social learning.
