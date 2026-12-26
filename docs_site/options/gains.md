# Gains

The gain sets how much weight the learners put on the newest observation when they update
their beliefs. With a gain \(g_t\) and regressors \(z_{t-1}\), recursive least squares (RLS) is

\[
R_t = R_{t-1} + g_t\left(z_{t-1} z_{t-1}' - R_{t-1}\right), \qquad
\phi_t = \phi_{t-1} + g_t R_t^{-1} z_{t-1}\left(v_t - \phi_{t-1}' z_{t-1}\right),
\]

equation by equation, each with its own \(R\). [Three other ways](#other-ways-to-update-beliefs) to update the
beliefs can take its place. A constant gain \(g\) means the learners weight
past data with a geometric decay; \(1/g\) is roughly their memory in quarters (0.05: about five
years).

| Option | Values (default first) | Meaning |
|---|---|---|
| `gain.rule` | `'constant'`, `'koz'`, `'decreasing'` | Constant gain, the endogenous gain of Kostyshyna, Özden and Zhang (2024; KOZ below), or a decreasing gain. The name is a function in `toolbox/+hetlearn/+gain/`. Project baseline: `'koz'` |
| `gain.value` | `0.0585` | The constant gain (Özden 2025, posterior mean), and the start of `'koz'`. In (0, 1]. Project baseline: 0.05 |
| `gain.by_var.<x>` | number | Gain of one variable: with `'constant'` its gain, with `'koz'` and `'per_variable'` its start value (ignored with a warning under `'common'`) |
| `gain.koz.mu` | `0.001` | Step size of the gain process; 0 gives the constant gain exactly |
| `gain.koz.gamma0` | `[]` | Start gain; `[]` = `gain.value` |
| `gain.koz.Rg0` | `0` | Start value of \(R^g\) |
| `gain.koz.bounds` | `[0.001 0.25]` | The gain stays inside; a `gain_bound` event each quarter a bound binds |
| `gain.koz.error` | `'rls'`, `'forecast'` | Signed error that drives the gain: the residual of the perceived law of motion, one step ahead, or the learners' expectation error \(x_t - f^{BR}_{t-1}\) (BR, for bounded rationality, labels the learners) |
| `gain.koz.error_scale` | `1` | Factor on that error; 1 = model units (percent per quarter for the Smets and Wouters (2007) model) |
| `gain.koz.structure` | `'common'`, `'per_variable'` | One gain process for every equation of the perceived laws of motion, or one per equation driven by its own error |
| `gain.koz.master` | `''` | `'common'` only: the variable whose error drives the gain; `''` = the first learning variable; a list = the mean of their errors, so a quarter in which any of them is missing skips the gain update |
| `gain.decreasing.t0` | `0` | `'decreasing'` only: the initial beliefs count as `t0 + 1` observations; >= 0 |
| `beliefs.update` | `'rls'`, `'sac'`, `'kf'`, `'social'`, `'fixed'` | Update by least squares, by [sample autocorrelations](#sample-autocorrelation-learning), with a [Kalman filter](#kalman-filter-learning) or by [social learning](#social-learning), or hold the beliefs at their [initial values](initial-beliefs.md) |
| `beliefs.kf.*` | | Settings of the [Kalman filter](#kalman-filter-learning) |
| `beliefs.social.*` | | Settings of [social learning](#social-learning) |

## The endogenous gain

KOZ (2024, eq. 9) use the adaptive step-size algorithm of Kostyshyna (2012). After \(x_t\) is
observed, with \(e_t\) the signed error (times `error_scale`) and \(P\) the projection on
`bounds`:

\[
\gamma_t = P\left[\gamma_{t-1} + \mu R^g_{t-1} e_t\right], \qquad
R^g_t = (1 - \gamma_{t-1}) R^g_{t-1} + e_t .
\]

The RLS update at the end of t uses \(g_t = \gamma_{t-1}\). The gain rises when errors keep the
same sign and falls when they alternate. It updates from the observed error whatever the
projection facility does with the beliefs.

Things to know:

- `mu = 0` reproduces the constant gain bit for bit.
- `mu` is scale dependent: the error enters both equations, so `mu` acts roughly with the
  square of `error_scale`. An `error_scale` of 4 (annualized percent) works like a 16 times
  larger `mu`.
- With `'koz'`, `res.learning.<x>` also holds `gain_R` (\(R^g_t\)).
- KOZ's Table 1 "R0 = 0.001" is the initial RLS moment matrix, not \(R^g_0\). It is set with
  `beliefs.init.method = 'user'` and only `beliefs.init.values.<x>.R` (example below).

## The decreasing gain

With `gain.rule = 'decreasing'` the gain falls with the number of updates, as in recursive least
squares with equal weights on all data (Evans and Honkapohja 2001, ch. 2). In the k-th quarter
of learning (k = 1 at `beliefs.init.date`)

\[
g_t = \frac{1}{t_0 + k + 1},
\]

with \(t_0\) = `gain.decreasing.t0`. The initial beliefs count as \(t_0 + 1\) observations, so
with the default \(t_0 = 0\) the gain is \(1/t\), with \(t\) the number of observations
including the initial beliefs: 1/2 at the first update, 1/3 at the second. The first update thus
averages the initial moment matrix \(R_0\) and the first data point, and \(R_t\) stays
invertible for a perceived law of motion (PLM) with several coefficients. With a constant-only PLM the belief is the
running mean of the data and the initial belief.

Things to know:

- The gain goes to zero. Learning from 1966Q1, the gain is 1/227 at the 2022Q2 origin, so the
  beliefs barely move over the forecast.
- A quarter without an update (event `rls_missing`) does not count. A gap in the database is not such a
  quarter: the history gives the learners the model's values there.
- The count carries on from the history into the forecast, density draws and evaluation
  origins, whatever the projection facility does with the beliefs.
- `gain.value` and `gain.by_var` are not used.

## Other ways to update beliefs

`beliefs.update` sets the recursion for all learners; the field `update` of an
[agent type](further-expectation-rules.md#agent-types-expectationstypes) sets it for one group of them.

### Sample autocorrelation learning

With `beliefs.update = 'sac'` the learners describe a variable by its sample mean \(a\) and its first-order
sample autocorrelation \(b\) (Hommes and Zhu 2014). Their model is an AR(1) around the mean,
\(x_t = a + b\,(x_{t-1} - a)\), so with data up to t-1 they forecast \(a + b^2(x_{t-1} - a)\) for t+1. After
quarter t they update the mean, the variance \(v\) and the autocorrelation with the gain \(g_t\):

\[
a_t = a_{t-1} + g_t e_t, \qquad
v_t = v_{t-1} + g_t\left(e_t^2 - v_{t-1}\right), \qquad
b_t = b_{t-1} + g_t\,\frac{e_t u_t - b_{t-1} e_t^2}{v_t},
\]

with \(e_t = x_t - a_{t-1}\) and \(u_t = x_{t-1} - a_{t-1}\).

- All `gain` options apply as with least squares.
- Least squares chooses the constant and the slope freely. Here the constant is \(a(1-b)\) and the slope is
  an autocorrelation. Once the initial beliefs have lost their weight, it satisfies
  \(\lvert b \rvert \le \sqrt{1-g}\) with a constant gain \(g\) and stays below one with a decreasing gain. It can
  exceed one in the first quarters, if the data start far from the initial mean, and later with an endogenous
  gain that rises quickly.
- Every PLM must be an AR(1) with a constant ([PLMs](plm.md#rules)).
- Beliefs that reproduce themselves are the same as under least squares
  ([`'equilibrium'`](initial-beliefs.md#the-methods)). When there are several, where learning ends depends on
  where it starts.
- The results hold the beliefs under the names of any AR(1), `alpha_<x>` = \(a(1-b)\) and `beta_<x>` =
  \(b\).

### Kalman-filter learning

With `beliefs.update = 'kf'` the learners believe that the coefficients of their PLMs change slowly and
always tend back to their initial values, and they track them with a Kalman filter (Slobodyan and Wouters
2012). Stack the equations of a group of learners as \(y_t = X_t \beta_t + u_t\), with \(\beta_t\) all their
coefficients and \(X_t\) the regressors. The learners believe

\[
\beta_{t+1} - \beta_0 = \rho\,(\beta_t - \beta_0) + v_{t+1}, \qquad
\operatorname{Var}(u_t) = \Sigma, \qquad \operatorname{Var}(v_t) = V .
\]

With \(\beta_t\) now the beliefs in force in quarter t and \(P_t\) their covariance matrix, the data of the
quarter give

\[
F_t = X_t P_t X_t' + \Sigma, \qquad G_t = P_t X_t' F_t^{-1}, \qquad
b_t = \beta_t + G_t\,(y_t - X_t \beta_t),
\]

and the beliefs for the next quarter are

\[
\beta_{t+1} = \beta_0 + \rho\,(b_t - \beta_0), \qquad
P_{t+1} = \rho^2\,(P_t - G_t X_t P_t) + V .
\]

| Option | Values (default first) | Meaning |
|---|---|---|
| `beliefs.kf.rho` | `0.97` | Persistence \(\rho\) of the coefficients, in [0, 1]; 1 is a random walk |
| `beliefs.kf.sigma_v` | `0.003` | Size of the shocks to the coefficients, >= 0: \(V = \sigma_v W^{-1}\) |
| `beliefs.kf.sigma_0` | `0.03` | Uncertainty about the initial beliefs, > 0: \(P_1 = \sigma_0 W^{-1}\) |
| `beliefs.kf.errors` | `'joint'`, `'separate'` | One filter with the full covariance matrix \(\Sigma\) of the errors, or covariances of zero, so that every equation is filtered on its own |

Here \(W = E[X_t' \Sigma^{-1} X_t]\) is the information in one quarter of data and \(\Sigma\) the covariance
matrix of the errors that \(\beta_0\) makes. The defaults are the values of Slobodyan and Wouters.

- The gain \(G_t\) of the filter depends on the data of the quarter. The `gain` options are not used.
- With `rho = 1`, a `sigma_v` of \(g^2\) is close to least squares with a constant gain \(g\) (Sargent and
  Williams 2005).
- In a quarter without data the beliefs still move back toward \(\beta_0\).
- `'joint'` stops when the errors of the learned variables are linearly dependent, as in a model with fewer
  shocks than learned variables (`hetlearn:rls:kfErrors`). `'separate'` avoids this.
- `R_<param>` in the results is the variance of a coefficient.
- `rho`, `sigma_v` and `sigma_0` are hard to tell apart in an [estimation](estimation.md). Slobodyan and
  Wouters estimate `rho` and fix the other two.

### Social learning

With `beliefs.update = 'social'` the learners run no regressions. Each of them has coefficients of its own for
the same kind of PLM, and they copy each other (Arifovic, Bullard and Kostyshyna 2013). In every quarter,
separately for the PLM of each variable:

1. **News** (mutation). Some of the agents change their coefficients by a random amount.
2. **Comparison** (fitness). The coefficients of an agent are judged by the squared errors that they would
   have made in the past, with less weight on older errors.
3. **Copying** (tournament selection). The agents meet in random pairs, and both leave with the more accurate
   coefficients of the two.

The model uses the average belief of all agents. Over time the agents move toward coefficients that would have
forecast well.

| Option | Values (default first) | Meaning |
|---|---|---|
| `beliefs.social.agents` | `Inf`, even whole number | Number of agents. `Inf` stands for very many agents, whose average belief and disagreement follow a formula without random numbers; a finite number is simulated |
| `beliefs.social.probability` | `0.3` | Share \(p\) of the agents who get news about a variable in a quarter, in (0, 1] |
| `beliefs.social.size` | `0.3` | Size of the news, > 0: the standard deviation of the change that it makes in the forecast |
| `beliefs.social.by_var.<x>` | number | Size of the news about one variable, in place of `size` |
| `beliefs.social.unit` | `'error'`, `'model'` | Unit of the size: the standard deviation of the forecast errors that the initial beliefs make, or the units of the model |
| `beliefs.social.memory` | `0.8` | Memory \(\lambda\) in [0, 1): the squared error of k quarters ago has the weight \(\lambda^k\) |
| `beliefs.social.coefficients` | `'all'`, `'constant'` | The coefficients that the agents learn; with `'constant'` the others keep their initial values |
| `beliefs.social.seed` | `0` | Random numbers, with a finite number of agents only |

The numbers 0.3, 0.3 and 0.8 are those of Grimaud, Salle and Vermandel (2025), who simulate 300 agents and
measure the size in the units of their model.

**News.** With \(n\) learned coefficients, \(R_0\) the second moments of the regressors at the
[initial beliefs](initial-beliefs.md) and \(s\) the size of the news in the units of the model, the news has the
covariance matrix

\[
N = \frac{s^2}{n}\, R_0^{-1} .
\]

For regressors of typical size it changes the forecast by a random amount with standard deviation \(s\), whatever
their units are.

**Comparison.** The accuracy of coefficients \(\theta\) is

\[
F_t(\theta) = -\sum_{k \ge 0} \lambda^k \left(v_{t-k} - \theta' z_{t-1-k}\right)^2
= \text{constant} - \frac{(\theta - b_t)' M_t\, (\theta - b_t)}{1-\lambda},
\]

with \(b_t\) and \(M_t\) the coefficients and moments of least squares with the constant gain
\(1-\lambda\). The agents therefore move toward the beliefs of a constant-gain regression. What differs from
least squares is how they get there, and how fast.

**Very many agents.** The beliefs are described by their average \(m\) and their covariance matrix \(V\) across
agents, and are treated as normally distributed before the copying. All agents get news in every quarter, with
the covariance matrix \(pN\), so \(\tilde V = V + pN\). For one coefficient and
\(d = (m - b)/\sqrt{\tilde V}\), the beliefs after the copying have

\[
m^{new} = m - \sqrt{\tilde V/\pi}\;\operatorname{erf}(d), \qquad
V^{new} = \tilde V \left(1 - \frac{2 e^{-d^2} + \operatorname{erf}(d)^2}{\pi}\right).
\]

For several coefficients the same moments are one-dimensional integrals, whose formulas are in the
[technical appendix](../reference/technical-appendix.md). Nothing is random, and the result does not depend on the
order, the units or the origin of the regressors. Only the product of `probability` and the square of `size`
matters.

**Simulated agents.** With a finite `beliefs.social.agents` the three steps are carried out agent by agent. When
news is rare, most agents stay close to the best beliefs and few are far away, so they disagree less than the
formula says. The average beliefs of the two versions move together. The random numbers depend on the seed, the
quarter and the equation only, so two runs that differ in a shock have the same news, and so do all draws of a
density forecast.

- After a large shift the average belief moves by about \(\sqrt p\) times the size of the news in a quarter,
  however large the errors are. Under least squares it moves in proportion to the error. An outlier therefore
  moves the beliefs little, and a lasting shift is learned slowly.
- The `gain` options are not used.
- Any PLM can be used. `coefficients = 'constant'` needs one with a constant (`hetlearn:rls:socialPlm`).
- In a quarter without data for a PLM its beliefs stay as they are.
- `R_<param>` in the results is the variance of a coefficient across agents, a measure of their disagreement.
- [Agent types](further-expectation-rules.md#agent-types-expectationstypes) that learn socially share the values
  of `beliefs.social`, and each type has agents of its own.
- An [estimation](estimation.md#what-the-likelihood-measures) needs `agents = Inf`.

In Grimaud, Salle and Vermandel (2025) the agents know everything about the economy except the long-run values
of the variables that they forecast. In the toolbox this is a population with one type, the rational
expectations (RE) forecast plus a learned mean of its error:

```matlab
cfg = a1_learn(); cfg.id = 'a1_social_long_run';
cfg.expectations.mode = 'learning';            % every agent learns
cfg.expectations.re_info = 'current';          % RE forecasts with the data of the quarter
cfg.expectations.types = {struct('name', 'SL', 'kind', 're_mean', 'update', 'social')};
cfg.beliefs.social.agents = 300;
res = hetlearn.run(cfg, 'save', false);
```

For given beliefs the model then has the solution of the paper, as long as the RE forecasts are
[anchored](re-agents.md), which is the default. The agents of the paper copy a belief about the long-run value
of a variable, those of the toolbox a belief about the mean error of its RE forecast. With one forward-looking
variable the two are the same up to the size of the news; with several they are close. The authors have their own
[Dynare toolbox](https://data.mendeley.com/datasets/fzmx3vkt66).

## Examples

```matlab
% Constant gain at the toolbox default
cfg = a1_learn(); cfg.id = 'a1_const0585';
cfg.gain.rule = 'constant';
cfg.gain.value = 0.0585;

% Constant gain 0.05, the baseline's start gain (model variant v4_const)
cfg = a1_learn(); cfg.id = 'v4_const';
cfg.gain.rule = 'constant';
cfg.gain.value = 0.05;

% A different constant gain for one variable
cfg = a1_learn(); cfg.id = 'a1_pinf_gain';
cfg.gain.rule = 'constant';
cfg.gain.by_var.pinf = 0.02;

% Endogenous gain with a larger step and the learners' forecast error as the driver
cfg = a1_learn(); cfg.id = 'a1_koz_fast';
cfg.gain.rule = 'koz';
cfg.gain.value = 0.05;
cfg.gain.koz.mu = 0.01;
cfg.gain.koz.error = 'forecast';

% One gain process per equation
cfg = a1_learn(); cfg.id = 'a1_koz_pervar';
cfg.gain.koz.structure = 'per_variable';

% One common process driven by inflation and wage errors
cfg = a1_learn(); cfg.id = 'a1_koz_master';
cfg.expectations.variables = {'pinf', 'w'};
cfg.gain.koz.master = {'pinf', 'w'};

% Decreasing gain 1/t, counting the initial beliefs as one observation (model variant v4_decreasing)
cfg = a1_learn(); cfg.id = 'v4_decreasing';
cfg.gain.rule = 'decreasing';

% Decreasing gain with initial beliefs worth 20 quarters: first gain 1/21
cfg = a1_learn(); cfg.id = 'a1_decreasing_t0';
cfg.gain.rule = 'decreasing';
cfg.gain.decreasing.t0 = 19;

% Sample autocorrelation learning with the baseline's gain
cfg = a1_learn(); cfg.id = 'a1_sac';
cfg.beliefs.update = 'sac';

% AR(2) learners with a Kalman filter; more persistent coefficients than the default
cfg = a1_learn(); cfg.id = 'a1_kf';
cfg.beliefs.plm.default = 'ar2';
cfg.beliefs.update = 'kf';
cfg.beliefs.kf.rho = 0.99;

% Social learning with very many AR(1) learners
cfg = a1_learn(); cfg.id = 'a1_social';
cfg.beliefs.update = 'social';

% The same with 300 simulated learners who learn the constant only
cfg = a1_learn(); cfg.id = 'a1_social_300';
cfg.beliefs.update = 'social';
cfg.beliefs.social.agents = 300;
cfg.beliefs.social.coefficients = 'constant';

% KOZ's initial moment matrix R0 = 0.001*I (AR(1): two coefficients)
cfg = a1_learn(); cfg.id = 'a1_koz_R0';
cfg.beliefs.init.method = 'user';
cfg.beliefs.init.values.pinf.R = 0.001*eye(2);
```

The gain after a run:

```matlab
res = hetlearn.run(a1_learn(), 'save', false);
g = res.learning.pinf.gain;
g(qq(2022, 2))                       % 0.0499
[min(g(qq(1966,1):qq(2022,2))), max(g(qq(1966,1):qq(2022,2)))]
```

## In the project

The baseline KOZ gain starts at 0.05 in 1966Q1 and stays within 0.047-0.052 over
1966Q1-2026Q2 (mean 0.049); it never hits a bound. It is 0.0499 at the 2022Q2 origin and
averages 0.0489 over the forecast. Model variant 4 holds it at 0.05:

| | `a1_learn` (KOZ) | `v4_const` (0.05) |
|---|---:|---:|
| Average inflation 2022Q3-2026Q2 (%) | 3.45 | 3.50 |
| Learners' share at the end of 2022Q2 | 0.591 | 0.595 |
| Largest difference in \(\beta\), 1966-2026 | | 0.012 |
| Largest difference in the share, 1966-2026 | | 0.004 |

With `mu = 0.001` and errors in percent per quarter the gain moves little, so the endogenous
and the constant gain give nearly the same results in the Smets and Wouters model.

The decreasing gain (`v4_decreasing`) differs more. Its learners weight every quarter since 1966Q1
equally, so new data move their beliefs less and less.

<figure class="hl-figure" markdown>
<figcaption markdown>**Perceived persistence of inflation under two gains**</figcaption>
<div class="hl-chart" data-chart="gain"></div>
<p class="hl-figure__note" markdown>The AR(1) coefficient of the learners' inflation rule. After 2022Q2 the lines follow the zero-shock forecast of Application 1.</p>
</figure>

Under the endogenous gain the learners forget old data, so perceived persistence falls in the 2010s and
jumps with the surge of 2021-2022. Under the decreasing gain it settles and moves only slowly after the
first two decades. At the 2022Q2 origin it is 0.91, against 1.06 under the endogenous gain: these learners do not
take the surge as a new regime. Average inflation over 2022Q3-2026Q2 is 3.12% instead of 3.45%.

Sample autocorrelation, Kalman-filter and social learning are compared with least squares in
[Application 7](../applications/app7-rules.md#results).
