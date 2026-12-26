# Application 7: further expectation rules

Rational expectations (RE) agents and AR(1) learners are one pair among many in the literature on bounded
rationality. How do thirteen other expectation rules change the forecast from the 2022Q2 inflation peak, and
how well does each fit the history?
{ .lead }

Each rule is a scenario in `scenarios/sw07/br_portfolio/` that starts from `a1_learn` and adds a
few lines, so it inherits the project baseline and runs Application 1. The options they use
are on the [Further expectation rules](../options/further-expectation-rules.md) options page.

| Rule | Scenario | What it changes | Value and source |
|---|---|---|---|
| Cognitive discounting on the learning set | `br05b_cd_learn` | inflation expectations of both types multiplied by \(m^h\) | \(m = 0.94\), Meggiorini and Milani (2021) |
| Myopia and anchoring | `br07_myopia_anchoring` | the inflation expectation of the price Phillips curve | \((\omega_f, b) = (0.52, 0.434)\), Angeletos and Huo (2021) |
| Diagnostic expectations | `br10_diagnostic` | the RE agents' expectations become diagnostic | \(\theta = 0.44\), L'Huillier, Singh and Yoo (2024) |
| Target believers | `br19_target_believers` | a third type that always forecasts the steady state | shares 1/3 each at the start; Hommes and Lustenhouwer (2019) |
| Intercept-only learners | `br23_intercept_only` | learners forecast the RE forecast plus a learned mean of its error | baseline gain; Gáti (2023), Carvalho, Eusepi, Moench and Preston (2023) |
| Mean-only learners | `br24_mean_only` | the learners' perceived law of motion keeps only the constant | baseline gain |
| Experience-based gain | `br26_experience` | the AR(1) learners use a constant gain of 0.018 | Malmendier and Nagel (2016), Nagel and Xu (2022) |
| Sample autocorrelation learning | `br20_sample_autocorrelation` | the AR(1) learners use the sample mean and the first-order autocorrelation of inflation | baseline gain; Hommes and Zhu (2014), Hommes, Mavromatis, Özden and Zhu (2023) |
| Kalman-filter learning | `br25_kalman_filter` | the learners use an AR(2) and update it with a Kalman filter | persistence of the coefficients 0.97, Slobodyan and Wouters (2012) |
| Social learning | `br28_social_learning` | every AR(1) learner has coefficients of its own and copies those of better forecasters | news for 30% of the learners a quarter, its size 0.3 standard deviations of the forecast errors, memory 0.8; Arifovic, Bullard and Kostyshyna (2013), Grimaud, Salle and Vermandel (2025) |
| Bayesian averaging | `br27_model_averaging` | the shares become the posterior probabilities of the RE and the AR(1) forecast | 1/2 each at the start; Evans, Honkapohja, Sargent and Williams (2013) |
| Four heuristics | `br17_heuristics` | four simple rules replace the RE agents and the learners | coefficients and switching from Assenza, Heemeijer, Hommes and Massaro (2021); Anufriev and Hommes (2012) |
| Level-k agents | `br01_level_k` | four types beside the RE agents: a learned mean, and levels 1 to 3 on it | 1/5 each at the start; Evans, Gibbs and McGough (2025) |

The transforms leave the expectations of the flexible-price block of the Smets and Wouters
(2007) model (SW07) out of their scope, `FLEX = {'invef', 'pkf', 'rkf', 'cf', 'labf'}`, so the
flexible-price economy behind potential output keeps its RE expectations.

## Results

Each panel shows one rule against the two reference paths of [Application 1](app1-peak.md).

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 1.** Inflation from the 2022Q2 peak under thirteen expectation rules</figcaption>
<div class="hl-chart" data-chart="rules"></div>
<p class="hl-figure__note" markdown>No shocks after 2022Q2. The two reference paths are the same in every panel.</p>
</figure>

Inflation stays high for longest when nobody has rational expectations after the peak. The four heuristics
have no such type, and Bayesian averaging has put all its weight on the AR(1) forecast since the early
1990s. Under averaging inflation climbs to almost 11% at the end of 2023 before it falls. Diagnostic
expectations come next: agents overreact to the news of the surge, and inflation rises above 9% before it
falls.

Cognitive discounting, myopia and anchoring, target believers, the experience-based gain and Kalman-filter
learning keep the slow disinflation of the baseline, and differ mostly in how fast it ends and whether
inflation undershoots. The last two give almost the same path. With level-k agents inflation drops sharply
in the first quarter and declines slowly after that, so from the end of 2023 it is higher than in the
baseline.

Learners who learn only a mean, with or without the RE forecast underneath, stay near the RE path, because
they never come to see inflation as persistent. Sample autocorrelation learning also stays close to it.
These learners' slope is an autocorrelation and remains below one here, while the slope of the baseline
learners is above one at the peak.

Social learning gives the path closest to RE, and it is the only rule with a lower average than RE. The
beliefs of these learners move by a limited step in a quarter, so at the peak they had taken in the surge of
2021-22 only in part. Their forecasts had missed it, and most agents had changed to the RE forecast.

The forecast from one quarter says little about which rule describes the data. Figure 2 ranks them by
their one-quarter-ahead forecast errors for inflation over the whole sample, using the Kalman filter of
each model.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 2.** In-sample inflation forecast errors relative to rational expectations</figcaption>
<div class="hl-chart" data-chart="rules_rmse"></div>
<p class="hl-figure__note" markdown>Root-mean-square errors from the Kalman history of each model. A value below one beats the RE model with information up to t-1.</p>
</figure>

Every rule beats rational expectations one quarter ahead except the intercept-only learners, whose
errors are about the same. Level-k agents fit best, followed by cognitive discounting, target believers
and mean-only learners. What they have in common is that they pull forecasts back toward a mean; for the
level-k agents it is the learned mean of level 0. Among the ways to update the learners' coefficients,
social learning has the smallest errors, ahead of sample autocorrelation learning; the
experience-based gain and Kalman-filter learning do slightly worse than the baseline. A good fit one quarter
ahead does not carry over to longer horizons: Bayesian averaging also improves on the baseline, and its path
from the peak is the farthest from the data.

<div class="numbers" markdown>

| Rule | Avg. inflation 2022Q3-2026Q2 (%) | Peak gap to RE (pp) | Shares at the end of 2022Q2 | Inflation RMSE, one-step (pp) | RMSE / RE(t-1) | Log likelihood |
|---|---:|---:|---|---:|---:|---:|
| RE(t-1), `a1_re` | 2.59 | | | 1.483 | 1.000 | −2182.1 |
| Baseline, `a1_learn` | 3.45 | 3.54 (2023Q1) | RE 0.409, BR 0.591 | 1.237 | 0.834 | −1839.8 |
| Cognitive discounting | 4.09 | 3.23 (2023Q1) | RE 0.416, BR 0.584 | 1.120 | 0.755 | −1709.4 |
| Myopia and anchoring | 3.42 | 3.68 (2023Q1) | RE 0.483, BR 0.517 | 1.209 | 0.816 | −1825.3 |
| Diagnostic expectations | 4.75 | 4.74 (2023Q1) | RE 0.456, BR 0.544 | 1.325 | 0.894 | −2025.7 |
| Target believers | 3.38 | 2.36 (2022Q4) | RE 0.340, BR 0.491, TB 0.169 | 1.121 | 0.756 | −1723.2 |
| Intercept-only learners | 2.94 | 0.69 (2022Q4) | RE 0.388, IO 0.612 | 1.488 | 1.004 | −2192.8 |
| Mean-only learners | 3.08 | 0.89 (2023Q4) | RE 0.710, BR 0.290 | 1.125 | 0.759 | −1702.6 |
| Experience-based gain | 3.06 | 2.11 (2022Q4) | RE 0.425, BR 0.575 | 1.247 | 0.841 | −1857.6 |
| Sample autocorrelation learning | 2.88 | 0.79 (2023Q1) | RE 0.615, BR 0.385 | 1.184 | 0.798 | −1774.6 |
| Kalman-filter learning | 3.06 | 2.29 (2022Q4) | RE 0.392, BR 0.608 | 1.264 | 0.853 | −1877.1 |
| Social learning | 2.54 | −0.26 (2022Q3) | RE 0.836, BR 0.164 | 1.166 | 0.786 | −1748.3 |
| Bayesian averaging | 8.79 | 8.74 (2024Q1) | RE 0.000, BR 1.000 | 1.137 | 0.767 | −1738.1 |
| Four heuristics | 6.79 | 6.66 (2023Q4) | ADA 0.440, WTR 0.459, STR 0.002, LAA 0.100 | 1.226 | 0.827 | −1864.1 |
| Level-k agents | 4.22 | 2.24 (2024Q1) | RE 0.284, L0 0.116, L1 0.163, L2 0.202, L3 0.234 | 1.096 | 0.739 | −1667.4 |

</div>

The peak gap is the largest difference from the RE path in either direction, in percentage points (pp). The root-mean-square
error (RMSE) is of annualized inflation, from the Kalman history (`history.mode = 'kalman'`) over
1966Q1-2026Q2; RE(t-1) is the RE model with t-1 information for inflation. The labels of the types are
explained with each rule below. The [projection facility](../options/projection-facility.md) acts in one of
these runs, Bayesian averaging: it refuses an explosive AR(1) in three quarters of the history and in
three of the forecast. The values come from `results/br_portfolio/app1_summary.csv` and `rmse_long.csv`.

## The thirteen rules

### Cognitive discounting on the learning set

Agents shrink their forecasts toward the steady state (Gabaix 2020). Here both types' inflation
expectations are multiplied by \(m^h\); with t-1 information \(h = 2\), so the factor is
\(0.94^2\). \(m = 0.94\) is Meggiorini and Milani's (2021) estimate for the US, 1960-2007, from
their own model rather than SW07.

```matlab
function cfg = br05b_cd_learn()
cfg = a1_learn();
cfg.id = 'br05b_cd_learn';
FLEX = {'invef', 'pkf', 'rkf', 'cf', 'labf'};
cfg.expectations.transforms = struct('kind', 'multiplier', 'types', 'all', ...
    'value', 0.94, 'scope', 'learning', 'exclude', {FLEX});
cfg.compare_with = {'a1_learn', 'a1_re'};
end
```

### Myopia and anchoring

Angeletos and Huo (2021) show that sticky, noisy information makes the Phillips curve behave
as if expectations were myopic and anchored to the past: the expectation becomes
\(\omega_f E\pi_{t+1} + b\,\pi_{t-1}\). The transform acts only in the price Phillips curve, for
all types, with \((\omega_f, \omega_b) = (0.52, 0.43)\) from their Table 1 and
\(b = 0.43/0.99 = 0.434\). SW07 keeps its own price indexation, so this backward weight comes on
top of it.

```matlab
function cfg = br07_myopia_anchoring()
cfg = a1_learn();
cfg.id = 'br07_myopia_anchoring';
cfg.expectations.transforms = struct('kind', 'myopia_anchoring', 'types', 'all', 'value', [0.52 0.434], ...
    'scope', {{'pinf@Phillips curve, price setting'}});
cfg.compare_with = {'a1_learn', 'a1_re'};
end
```

### Diagnostic expectations

Diagnostic agents overreact to news: their forecast is
\((1+\theta) E_t x_{t+1} - \theta E_{t-1} x_{t+1}\) (one-period memory). Here they replace the RE
agents for every forward-looking expectation outside the flexible-price block; the learners
are unchanged. Because the baseline RE type uses t-1 information, the reference forecast of
inflation is the anchored \(E_{t-2}\pi_{t+1}\). \(\theta = 0.44\) is L'Huillier, Singh and Yoo's
(2024) estimate in SW07 with Rotemberg pricing.

```matlab
function cfg = br10_diagnostic()
cfg = a1_learn();
cfg.id = 'br10_diagnostic';
FLEX = {'invef', 'pkf', 'rkf', 'cf', 'labf'};
cfg.expectations.transforms = struct('kind', 'diagnostic', 'types', {{'RE'}}, 'value', 0.44, ...
    'scope', 'all', 'exclude', {FLEX});
cfg.compare_with = {'a1_learn', 'a1_re'};
end
```

### Target believers

A third type of agent always forecasts the inflation target, the steady state (0 in
deviations); its share measures the credibility of the target (Hommes and Lustenhouwer 2019).
The three types switch as in the baseline (intensity of choice 2, memory 0.8), starting from a
third each.

```matlab
function cfg = br19_target_believers()
cfg = a1_learn();
cfg.id = 'br19_target_believers';
cfg.expectations.types = {struct('name', 'RE', 'kind', 're'), struct('name', 'BR', 'kind', 'plm'), ...
    struct('name', 'TB', 'kind', 'rule', 'rule', '0')};
cfg.shares.init = struct('RE', 1/3, 'BR', 1/3, 'TB', 1/3);
cfg.compare_with = {'a1_learn', 'a1_re'};
end
```

`BR` is the code's name for the baseline learners (bounded rationality). The rule can be any
fixed linear expression, for example a naive forecaster
`struct('name', 'NV', 'kind', 'rule', 'rule', 'x{-1}')`, or one with named constants,
`'rule', struct('expr', 'a*x{-1}', 'params', struct('a', 0.5))`.

### Intercept-only learners

The learners know the structure of the economy (they use the RE forecast) but not its long-run
level: they forecast the RE forecast plus a learned mean \(\bar a\) of that forecast's own
error, \(x_t - E^{RE}_{t-1} x_t\) (Gáti 2023; Carvalho, Eusepi, Moench and Preston 2023). The
mean is learned with the baseline's endogenous gain of Kostyshyna, Özden and Zhang (2024). They
replace the AR(1) learners and switch against the RE agents as in the baseline. Gáti's smooth
anchoring function is not part of this rule, so the paths stay close to RE.

```matlab
function cfg = br23_intercept_only()
cfg = a1_learn();
cfg.id = 'br23_intercept_only';
cfg.expectations.types = {struct('name', 'RE', 'kind', 're'), struct('name', 'IO', 'kind', 're_mean')};
cfg.compare_with = {'a1_learn', 'a1_re'};
end
```

With \(\bar a\) held at 0 this type forecasts exactly as the RE type. Its learned mean is
`res.learning.pinf_feRE__IO.alpha_pinf_feRE__IO`.

### Mean-only learners

The learners' inflation perceived law of motion keeps only the constant, so their forecast is
the learned mean: adaptive expectations by exponential smoothing,
\(\alpha_t = \alpha_{t-1} + g_t(\pi_t - \alpha_{t-1})\), with the baseline's endogenous gain.
No new option is needed.

```matlab
function cfg = br24_mean_only()
cfg = a1_learn();
cfg.id = 'br24_mean_only';
cfg.beliefs.plm.by_var.pinf = struct('regressors', {{}}, 'constant', true);
cfg.compare_with = {'a1_learn', 'a1_re'};
end
```

### Experience-based gain

In Malmendier and Nagel (2016) people weight the inflation they have lived through; in the
aggregate this is close to constant-gain learning with a gain of about 0.018 per quarter
(Nagel and Xu 2022; Malmendier and Nagel's best-matching constant gain is 0.0175). The AR(1)
learners use this gain instead of the baseline's endogenous gain. Cohorts are not modeled.

```matlab
function cfg = br26_experience()
cfg = a1_learn();
cfg.id = 'br26_experience';
cfg.gain.rule = 'constant';
cfg.gain.value = 0.018;
cfg.compare_with = {'a1_learn', 'a1_re'};
end
```

### Sample autocorrelation learning

The learners describe inflation by two statistics that are easy to compute, its sample mean \(a\) and its
first-order sample autocorrelation \(b\) (Hommes and Zhu 2014; Hommes, Mavromatis, Özden and Zhu 2023). Their
model of inflation is

\[
\pi_t = a + b\,(\pi_{t-1} - a),
\]

and with data up to t-1 they forecast \(a + b^2(\pi_{t-1} - a)\) for t+1. The two statistics are updated with
the baseline's endogenous gain. Least squares, in contrast, chooses the constant and the slope freely and
can find a slope above one. The recursion is on the
[Gains](../options/gains.md#sample-autocorrelation-learning) page.

```matlab
function cfg = br20_sample_autocorrelation()
cfg = a1_learn();
cfg.id = 'br20_sample_autocorrelation';
cfg.beliefs.update = 'sac';
cfg.compare_with = {'a1_learn', 'a1_re'};
end
```

### Kalman-filter learning

The learners use an AR(2) and believe that its coefficients \(\beta_t\) drift around their initial
values \(\beta_0\) (Slobodyan and Wouters 2012):

\[
\beta_{t+1} - \beta_0 = \rho\,(\beta_t - \beta_0) + v_{t+1}, \qquad \rho = 0.97 .
\]

They track the coefficients with a [Kalman filter](../options/gains.md#kalman-filter-learning). How far a
forecast error moves them depends on the data of the quarter and not on a gain option, and old errors
fade because the coefficients are pulled back to \(\beta_0\). The values of the filter are those of
Slobodyan and Wouters.

```matlab
function cfg = br25_kalman_filter()
cfg = a1_learn();
cfg.id = 'br25_kalman_filter';
cfg.beliefs.plm.default = 'ar2';
cfg.beliefs.update = 'kf';
cfg.compare_with = {'a1_learn', 'a1_re'};
end
```

### Social learning

The learners use an AR(1), but each of them has a constant and a slope of its own, and nobody runs a
regression (Arifovic, Bullard and Kostyshyna 2013). In every quarter some learners receive news that changes
their two coefficients by a random amount. The learners then meet in pairs, compare the squared errors that their
coefficients would have made in the past, and both keep the better ones. The model uses the average belief.

The squared error of k quarters ago has the weight \(\lambda^k\), \(\lambda = 0.8\), so the learners move toward the
coefficients of least squares with a constant gain of \(1 - \lambda\). They do not jump there: however large the
errors are, the average belief moves in a quarter by about

\[
\sqrt{p}\, s,
\]

with \(p\) the share of learners who receive news and \(s\) the size of the news. This makes the beliefs
robust to outliers and slow after a lasting change.

The scenario has very many learners, whose average belief follows a formula without random numbers
([Social learning](../options/gains.md#social-learning)). In Grimaud, Salle and Vermandel (2025) the agents learn
only the long-run values of the variables; the same page shows how to set this up.

```matlab
function cfg = br28_social_learning()
cfg = a1_learn();
cfg.id = 'br28_social_learning';
cfg.beliefs.update = 'social';
cfg.compare_with = {'a1_learn', 'a1_re'};
end
```

### Bayesian averaging

The RE forecast and the learned AR(1) forecast are treated as two statistical models of inflation. Each
quarter Bayes' rule revises their probabilities, and the expectation in the model is the average of the
two forecasts with these probabilities as weights (Evans, Honkapohja, Sargent and Williams 2013):

\[
w_{k,t+1} = \frac{w_{k,t}\, p_k(e_{k,t})}{\sum_j w_{j,t}\, p_j(e_{j,t})},
\]

with \(e_{k,t}\) the forecast error of model k and \(p_k\) its density, which widens with the model's own
past errors ([details](../options/further-expectation-rules.md#bayesian-weights)). Evidence adds up
over the sample, so in the end one model has all the weight. With all weight on the learners an explosive
AR(1) would drive the economy alone. The scenario therefore checks the learners' AR(1) as
well as the model (`'plm_alm'`).

```matlab
function cfg = br27_model_averaging()
cfg = a1_learn();
cfg.id = 'br27_model_averaging';
cfg.switching.rule = 'bayes';
cfg.projection.facility = 'plm_alm';
cfg.compare_with = {'a1_learn', 'a1_re'};
end
```

### Four heuristics

In laboratory experiments most participants forecast with one of a few simple rules and change to another
when it does better (Anufriev and Hommes 2012; Assenza, Heemeijer, Hommes and Massaro 2021). Four of them
replace the RE agents and the learners. With \(f_t\) the forecast of \(\pi_{t+1}\) made in t and
\(m_{t-1}\) the average of inflation up to t-1:

| Type | Rule | Forecast \(f_t\) |
|---|---|---|
| `ADA` | adaptive expectations | \(0.65\,\pi_{t-1} + 0.35\,f_{t-1}\) |
| `WTR` | weak trend following | \(\pi_{t-1} + 0.4\,(\pi_{t-1} - \pi_{t-2})\) |
| `STR` | strong trend following | \(\pi_{t-1} + 1.3\,(\pi_{t-1} - \pi_{t-2})\) |
| `LAA` | anchoring and adjustment | \(0.5\,(m_{t-1} + \pi_{t-1}) + (\pi_{t-1} - \pi_{t-2})\) |

The coefficients and the switching are those of Assenza et al. Fitness is the score that participants earn,
\(100/(1 + |e|)\) for a forecast error \(e\), and in every quarter 90% of the agents keep their
rule. Their intensity of choice, 0.4, belongs to a fitness that adds up the scores; the toolbox averages
them, so it becomes 0.4/(1 - 0.7). Errors are in percent per quarter here and annualized in the
experiments.

```matlab
function cfg = br17_heuristics()
cfg = a1_learn();
cfg.id = 'br17_heuristics';
cfg.expectations.types = {struct('name', 'ADA', 'kind', 'rule', 'rule', '0.65*x{-1} + 0.35*self{-1}'), ...
    struct('name', 'WTR', 'kind', 'rule', 'rule', 'x{-1} + 0.4*(x{-1} - x{-2})'), ...
    struct('name', 'STR', 'kind', 'rule', 'rule', 'x{-1} + 1.3*(x{-1} - x{-2})'), ...
    struct('name', 'LAA', 'kind', 'rule', 'rule', '0.5*(mean + x{-1}) + (x{-1} - x{-2})', ...
        'gain', struct('rule', 'decreasing'))};
cfg.switching.performance = 'score';
cfg.switching.intensity = 0.4/(1 - 0.7);
cfg.switching.memory = 0.7;
cfg.switching.inertia = 0.9;
cfg.compare_with = {'a1_learn', 'a1_re'};
end
```

### Level-k agents

A level-k agent knows how the economy works but assumes that everyone else reasons one step less (Evans,
Gibbs and McGough 2025). Level 0 (`L0`) forecasts the mean of inflation that it has learned. Level 1
forecasts correctly for an economy in which everyone is of level 0, level 2 for one in which everyone is
of level 1, and so on. If inflation depended only on its own expectation,
\(\pi_t = d + b\,E_t \pi_{t+1}\), and level 0 expected \(a\), level k would expect

\[
T^k(a), \qquad T(a) = d + b\,a .
\]

In the Smets and Wouters model the toolbox solves the economy of each level every quarter
([Level-k agents](../options/further-expectation-rules.md#level-k-agents)). Levels 0 to 3 and the RE agents
start with equal shares and switch as in the baseline. Evans, Gibbs and McGough let the shares follow a
replicator dynamic instead.

```matlab
function cfg = br01_level_k()
cfg = a1_learn();
cfg.id = 'br01_level_k';
cfg.expectations.types = {struct('name', 'RE', 'kind', 're'), struct('name', 'L0', 'kind', 'rule', 'rule', 'mean'), ...
    struct('name', 'L1', 'kind', 'level', 'base', 'L0', 'k', 1), ...
    struct('name', 'L2', 'kind', 'level', 'base', 'L0', 'k', 2), ...
    struct('name', 'L3', 'kind', 'level', 'base', 'L0', 'k', 3)};
cfg.compare_with = {'a1_learn', 'a1_re'};
end
```

## Running the rules

All thirteen and the two references:

```matlab
run_br_app1('run')          % a1_re, a1_learn, then the thirteen rules; about 3 minutes
run_br_app1('csv')          % results/br_portfolio/app1_*.csv
run_br_portfolio('irf')     % impulse responses from each rule's own 2019Q4 state
run_br_portfolio('rmse')    % Kalman histories: one-step RMSE and log likelihood, 1966Q1-2026Q2
run_br_portfolio('csv')     % results/br_portfolio/irf_*.csv, rmse_*.csv
```

Each rule on its own: `res = hetlearn.run(br19_target_believers());`.
