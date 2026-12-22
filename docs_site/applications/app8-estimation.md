# Application 8: estimated expectations

Do US data prefer agents who learn to agents with rational expectations (RE) once every parameter is
estimated? And where does the persistence of inflation come from in each case?
{ .lead }

**The data prefer learning.** The version in which every agent learns fits best, the one with switching
comes second and rational expectations last. The three also disagree about the source of persistence:
persistent cost-push shocks when all agents are rational, beliefs when all of them learn, and a mix of
beliefs and price indexation when agents switch. The advantage of learning ends with the sample, though: in the
pandemic and the inflation surge that followed, rational expectations predict better.

## Three estimations

The model is the three-equation New Keynesian model of Özden (2025): an IS curve, a Phillips curve and an
interest-rate rule. Three scenarios estimate it on the same data with the same priors
([Estimation](../options/estimation.md) explains the options). They differ in who forecasts inflation:

| Scenario | Inflation expectations | Estimated parameters |
|---|---|---|
| `est_ijcb3_re` | rational | 13 of the model |
| `est_ijcb3_learners` | every agent learns, with an AR(1) rule | the same and the gain |
| `est_ijcb3_learn` | rational agents and learners, whose shares follow past forecast errors | the same, the gain, and memory and intensity of choice |

Expectations of the output gap are rational in all three. Rational agents know the current quarter, while the
learners forecast from data up to the quarter before.

The data are the US output gap, CPI inflation and the federal funds rate, 1960Q1 to 2019Q4, after three years
that only start the filter. The funds rate counts as missing while it was at its lower bound. The priors are
those of Özden (2025), Table C.1.

This is not a replication of that paper, which also uses survey expectations and has a second policy regime
at the lower bound. The model package has neither, so the marginal likelihoods here cannot be compared with
the published ones.

## Which expectations fit best

The marginal likelihood measures how well a model predicted the data, averaged over its parameters. It
charges for parameters that do not help, so the three versions can be compared although they differ in size.

<div class="numbers" markdown>

| Expectations | Log likelihood at the mode | Log marginal likelihood | Difference from RE |
|---|---:|---:|---:|
| Rational | −536.4 | −570.9 | |
| Learners only | −523.7 | −562.7 | +8.2 |
| Switching | −518.1 | −567.8 | +3.1 |

</div>

Learners only come first. At its mode switching fits the data even better, but it has more parameters and its
best fit lies where the priors put little weight. The marginal likelihood counts both against it.

The learners' older information is not what helps them. Rational agents who also forecast inflation from data up
to the quarter before fit worse than those who know the current quarter (`expectations.re_info = 'lagged'` in
the first scenario). Figure 1 shows in which years the learners gain.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 1.** Fit of the versions with learning over the sample</figcaption>
<div class="hl-chart" data-chart="est_fit" data-columns="1"></div>
<p class="hl-figure__note" markdown>Log likelihood of each quarter at the posterior mode minus the one with rational expectations, summed from 1960Q1. A rising line means that learning predicts the quarter better.</p>
</figure>

Both versions gain on RE in the 1970s and again after 2000. They part ways in the disinflation of the early
1980s. The learners still expected high inflation then, and the version in which everybody learns loses all
that it had gained. With switching most agents had left the learners' rule by that time (Figure 4), and the
loss is small.

The estimations use no data after 2019. In the ten quarters that follow, RE predict better than both versions
with learning. The learners were slower to see inflation rise in 2021, and the version with switching, in
which demand shocks are estimated to be small, was hit hardest by the swings of output during the pandemic.

## Where the persistence of inflation comes from

US inflation is persistent, and each version has its own way of producing that. Figure 2 compares the
posterior densities of the parameters that matter for it, and of two others.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 2.** Model parameters under three kinds of expectations</figcaption>
<div class="hl-chart" data-chart="est_parameters"></div>
<p class="hl-figure__note" markdown>Prior and posterior densities. Four chains per version, half of the draws discarded.</p>
</figure>

Under RE the persistence comes from outside: cost-push shocks are autocorrelated, with a coefficient of
about three quarters, and there is almost no indexation. With learners only the same shocks lose their
persistence and become about three times as large. An AR(1) rule that is updated every quarter carries
inflation forward, so the shocks no longer have to. With switching that rule is not always in use, and the
estimates add indexation: past inflation gets about half of the weight in the Phillips curve.

The slope of the Phillips curve is about three times as large with learners only as in the other two versions.
Rational agents price in the output gaps they expect, so a small slope is enough. Learners look at past
inflation, and only the current gap is left to move prices. Risk aversion and the policy response to inflation
differ by less than the width of their densities.

## How fast agents learn

The gain says how strongly the learners revise their rule after a forecast error. Memory and intensity of
choice say how long past errors count and how quickly agents move to the better forecast.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 3.** Learning parameters</figcaption>
<div class="hl-chart" data-chart="est_learning"></div>
<p class="hl-figure__note" markdown>Prior and posterior densities, as in Figure 2. Without switching there is no memory or intensity of choice to estimate.</p>
</figure>

The gain is between 0.05 and 0.07, so an observation loses half of its weight after about three years. With
learners only its density has two peaks. The likelihood jumps between them: with a larger gain the
[projection facility](../options/projection-facility.md) has to hold back the beliefs in one more quarter of
the first oil crisis.

Under switching, an old forecast error loses half of its weight within a year, and agents react to the errors
strongly: if one rule keeps missing inflation by one percentage point and the other by two, more than four out
of five agents end up with the better one. Beyond that the data say little about the intensity of choice: its
density is even wider than the prior and lies further to the right.

## Beliefs and shares over sixty years

At the estimates the filter also delivers what the learners believed in each quarter and how many there were.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 4.** Beliefs and shares at the estimated parameters</figcaption>
<div class="hl-chart" data-chart="est_history" data-columns="1"></div>
<p class="hl-figure__note" markdown>Kalman history at the posterior mode, to 2022Q2; forecast afterwards. The parameters are estimated on data up to 2019Q4.</p>
</figure>

In the oil crises of the 1970s the learners came close to expecting every change of inflation to last. Their
perceived persistence then stays between 0.6 and 0.8 for two decades and falls to about 0.2 in the years after
2003, when deviations of inflation from its average had become short-lived. The RE model has the same persistence in
every year and cannot follow, and these are the years in which the versions with learning gain in Figure 1.
In 2021 the learners change their minds again: within six quarters their perceived persistence is back at 0.7.

The share of learners is low from the first oil crisis to 1984 and again in 2022, when inflation was high and
its turns were sharp. In the calmer years between, most agents use the learners' rule, and after the financial
crisis nearly all of them do.

## The forecast from the inflation peak

[Application 1](app1-peak.md) asks how fast inflation comes down from its peak in 2022Q2 when no further
shocks arrive. Figure 5 asks the same of the three estimated versions. Each starts from its own history of
beliefs, shares and shocks.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 5.** Inflation and the policy rate from the 2022Q2 peak at the estimates</figcaption>
<div class="hl-chart" data-chart="est_forecast" data-columns="2"></div>
<p class="hl-figure__note" markdown>No shocks after 2022Q2. Posterior modes.</p>
</figure>

All three start from inflation above 9% and bring it down within two years. With RE and with learners only it
settles between 3.5% and 4%, somewhat above where inflation has been since. With switching it falls almost to zero, and the
reason is demand, not learning. In 2022 the policy rate was far below inflation while the output gap was small.
The model can only explain this with a negative demand shock, and in this version demand shocks are close to
permanent, so the drag stays for years and keeps the policy rate low as well. Without that shock, inflation
would come down more slowly than in the other two versions.

## More than one maximum

Inflation in this model can be persistent because cost-push shocks are or because prices are indexed to past
inflation, and the posterior has a maximum for each. Under RE the first is the higher one. The search from the
published parameter values ends at the second, about seven log points lower, so a single search would have
given the wrong estimates. The scenarios therefore start ten searches under RE, four with learners only and
eight with switching; six, four and four of them end at the best point. `est.mode.searches` lists where each
one ended.

With learning, the best point also lies right at a jump of the likelihood, where the projection facility
starts to act in another quarter. The density is not close to normal there, so the table has the marginal
likelihoods from the draws and not the Laplace approximation at the mode. Under RE, where both can be
computed, they agree.

## The scenario files

The two versions with learning inherit data, priors and fixed parameters from the first, so nothing but the
expectations differs:

```matlab
cfg = est_ijcb3_re();                    % data, priors, 13 parameters
c = i1_learn();                          % the package's learning scenario
cfg.id = 'est_ijcb3_learn';
cfg.expectations = c.expectations;
cfg.gain = c.gain;                       % start values
cfg.switching = c.switching;
cfg.estimation.params(end+1:end+3, :) = {
    'gain.value',           'gamma', 0.035, 0.015, 0,  1
    'switching.memory',     'beta',  0.5,   0.2,   [], []
    'switching.intensity',  'gamma', 5,     2,     [], []};
cfg.estimation.mode.starts = 8;          % searches
cfg.estimation.sampler.draws = 30000;    % per chain
```

The trends of inflation and the interest rate are fixed at their sample means, because without survey data
the learners' own intercept can take over their role. The file `est_ijcb3_re.m` gives the details.

## Running it

```matlab
setup_paths
re = hetlearn.estimate(est_ijcb3_re());              % about half an hour
learners = hetlearn.estimate(est_ijcb3_learners());  % about 6 hours
switching = hetlearn.estimate(est_ijcb3_learn());    % about 19 hours
T = hetlearn.compare_estimates({re, learners, switching})
res = hetlearn.run(i1_learn_estimated());            % seconds
```

With learning, every draw solves the model once per quarter. The searches and chains of an estimation can
run side by side in several MATLAB sessions ([Long estimations](../options/estimation.md#long-estimations)).
The forecasts read the estimates kept in `models/ijcb3/estimates/`, so they run without repeating the
estimation.

### Reference

- Özden, T. (2025). Heterogeneous expectations and the business cycle. *International Journal of Central
  Banking* 21(1).
