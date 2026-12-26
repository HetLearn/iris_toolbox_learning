---
hide:
  - navigation
  - toc
title: HetLearn
---

<div class="hl-hero" markdown>
<div markdown>

# HetLearn

Forecasts and policy scenarios when not everyone has rational expectations.
{ .lead }

HetLearn is a MATLAB toolbox built on the IRIS Toolbox. It takes a linear macroeconomic model with
rational expectations, lets part of the population learn from past data instead, and runs the
model forward with expectations updating every quarter. It also estimates such models.

[Quick start](getting-started/quick-start.md){ .md-button .md-button--primary }
[Main tutorial](applications/app1-peak.md){ .md-button }

</div>
<figure class="hl-figure" markdown>
<figcaption><strong>US inflation from the 2022Q2 peak, if no further shocks had hit</strong></figcaption>
<div class="hl-chart" data-chart="app1" data-panels="inflation" data-columns="1" data-table="no"></div>
</figure>
</div>

**Disclaimer.** This is a Claude-assisted project. The code, tests and documentation were
developed with Anthropic's Claude, in particular Claude Opus 5.5, under the author's direction
and review.
{ .hl-notice }

<div class="hl-part" markdown>
<div markdown>

## What it shows

</div>
<div markdown>

The chart above is the main example of these pages: the Smets and Wouters (2007) model of the US
economy, started at the inflation peak of 2022Q2. When every agent has rational expectations,
inflation drops quickly. When part of the population forecasts inflation from its own recent past,
the surge is expected to last, and that expectation keeps inflation high for longer. Average
inflation over the next four years is 3.45% with learners and 2.59% without them.
[Application 1](applications/app1-peak.md) takes this example from the scenario files to the
results.

</div>
</div>

<div class="hl-part" markdown>
<div markdown>

## How one quarter works

</div>
<div markdown>

Two groups of agents forecast the same variable. **Rational expectations (RE) agents** use the
solution of the model. **Learners** use a simple perceived law of motion (PLM), such as an AR(1)
for inflation. In each quarter:

1. Both groups forecast. The expectation in the model is the average of the two forecasts, weighted
   by the population shares.
2. The model is solved with these expectations and gives the outcome of the quarter.
3. Learners compare the outcome with their forecast and update the coefficients of their rule by
   recursive least squares.
4. The shares move toward the group with the smaller recent forecast errors.

The new beliefs and shares enter the next quarter. The switching between groups follows Özden (2025,
*International Journal of Central Banking* 21(1)); the [technical appendix](reference/technical-appendix.md)
has every equation and timing convention.

</div>
</div>

<div class="hl-part" markdown>
<div markdown>

## Applications

Nine worked examples, each with its scenario files and results: seven on the Smets and Wouters model
and two estimations on smaller models.
{ .hl-side }

</div>
<div class="hl-cards">
<a class="hl-card" href="applications/app1-peak/"><span class="hl-spark" data-chart="app1" data-panel="inflation"></span><strong>Peak forecast</strong><span>How fast does inflation fall from the 2022Q2 peak without new shocks?</span></a>
<a class="hl-card" href="applications/app2-replay/"><span class="hl-spark" data-chart="replay" data-panel="inflation"></span><strong>Shock replay</strong><span>What do the shocks of 2022-2026 do in an economy with learners?</span></a>
<a class="hl-card" href="applications/app3-policy/"><span class="hl-spark" data-chart="policy" data-panel="inflation"></span><strong>Policy deviations</strong><span>What if the policy rate had been one percentage point lower or higher?</span></a>
<a class="hl-card" href="applications/app4-ramsey/"><span class="hl-spark" data-chart="ramsey" data-panel="learn_gap"></span><strong>Ramsey policy</strong><span>What would optimal policy have done from the peak?</span></a>
<a class="hl-card" href="applications/app5-density/"><span class="hl-spark" data-chart="density" data-panel="markup_inflation"></span><strong>Density forecasts</strong><span>How much wider is the range of outcomes with learners?</span></a>
<a class="hl-card" href="applications/app6-history/"><span class="hl-spark" data-chart="inversion" data-panel="share"></span><strong>History and decompositions</strong><span>Which shocks drove inflation according to the learning model?</span></a>
<a class="hl-card" href="applications/app7-rules/"><span class="hl-spark" data-chart="rules" data-panel="br10_diagnostic"></span><strong>Further expectation rules</strong><span>How do thirteen other rules change the forecast?</span></a>
<a class="hl-card" href="applications/app8-estimation/"><span class="hl-spark" data-chart="est_fit" data-panel="fit"></span><strong>Estimated expectations</strong><span>Which expectations do the data prefer when every parameter is estimated?</span></a>
<a class="hl-card" href="applications/app9-published-posterior/"><span class="hl-spark" data-chart="published" data-panel="psi1"></span><strong>A published posterior</strong><span>Does the estimation reproduce a posterior computed elsewhere?</span></a>
</div>
</div>

<div class="hl-part" markdown>
<div markdown>

## What can be set

Every topic has its own page with working code. The [options overview](options/index.md) explains how
settings reach a run.
{ .hl-side }

</div>
<div class="hl-topics" markdown>
<div markdown>

### Expectations

- [Who has which expectations](options/expectations.md), for any set of forward-looking variables
- [RE agents](options/re-agents.md), anchored or model-consistent
- [Timing and information](options/timing.md) of each group
- [Further expectation rules](options/further-expectation-rules.md), from cognitive discounting to
  level-k agents

</div>
<div markdown>

### Learning

- [Perceived laws of motion](options/plm.md): AR(1), AR(2), regressions, vector autoregressions
- [Gains](options/gains.md): constant, decreasing or endogenous; sample autocorrelation, Kalman-filter and
  social learning
- [Initial beliefs](options/initial-beliefs.md) from the model, the data or the user
- [Shares and switching](options/switching.md) between the groups
- [Projection facility](options/projection-facility.md), which keeps the model stable

</div>
<div markdown>

### Simulation

- [Shocks and conditions](options/forecasts-conditions.md) on the forecast path
- [Monetary policy](options/policy.md): the model's rule or Ramsey policy
- [Density forecasts](options/densities.md) with learning in every draw
- [History modes](options/history-modes.md), including a Kalman filter for the learning model

</div>
<div markdown>

### Estimation and diagnostics

- [Estimation](options/estimation.md) of model and learning parameters
- [Shock decompositions](options/decompositions.md) with moving beliefs
- [Forecast evaluation](options/evaluation.md) in real time
- [Output files](reference/functions-outputs.md) of a run

</div>
</div>
</div>

<div class="hl-part" markdown>
<div markdown>

## Requirements and scope

</div>
<div markdown>

- **MATLAB R2025a and IRIS release 20230622.** The toolbox is developed and tested on these two
  versions ([Installation](getting-started/installation.md)).
- **Linear IRIS models** with forward-looking terms (`x{+1}`). No model-specific code is needed: a
  model file, its parameters, a database and a short specification are enough
  ([Adding a model](adding-a-model.md)).
- **Published parameter values.** The model packages use the parameters published by their authors.
  The parameters of any package can be [estimated](options/estimation.md), by Bayesian methods.

</div>
</div>

<div class="hl-part" markdown>
<div markdown>

## License and citation

</div>
<div markdown>

The code is released under the MIT License
([`LICENSE`](https://github.com/HetLearn/iris_toolbox_learning/blob/main/LICENSE)). To cite
the method and the toolbox:

```bibtex
@article{ozden2025hetexp,
  author  = {{\"O}zden, Tolga},
  title   = {Heterogeneous Expectations and the Business Cycle},
  journal = {International Journal of Central Banking},
  volume  = {21},
  number  = {1},
  year    = {2025}
}

@misc{hetlearn,
  author       = {{\"O}zden, Tolga},
  title        = {{HetLearn}: a {MATLAB} toolbox for heterogeneous expectations in {IRIS} models},
  year         = {2026},
  howpublished = {\url{https://github.com/HetLearn/iris_toolbox_learning}}
}
```

### References

- Özden, T. (2025). Heterogeneous expectations and the business cycle. *International Journal
  of Central Banking* 21(1).
- Kostyshyna, O., T. Özden and Y. Zhang (2024). Bank of Canada Staff Working Paper 2024-14
  (endogenous gain).
- Smets, F. and R. Wouters (2007). Shocks and frictions in US business cycles: a Bayesian DSGE
  approach. *American Economic Review* 97(3), 586-606.
- IRIS Toolbox, release 20230622: <https://github.com/IRIS-Solutions-Team/IRIS-Toolbox>.

</div>
</div>
