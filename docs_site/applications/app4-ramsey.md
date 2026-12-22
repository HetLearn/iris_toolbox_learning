# Application 4: Ramsey policy against the Taylor rule

From the 2022Q2 peak, what would optimal policy under commitment do instead of following the Taylor rule,
under rational expectations (RE) and with learners in the economy?
{ .lead }

The planner minimizes a weighted sum of squared deviations of inflation, the output gap and the policy
rate ([the loss](#the-loss)). Four sets of weights are run, which differ in how much the output gap and changes
of the rate count.

## Results

Figure 1 starts with the balanced weights, where the output gap has half the weight of inflation. The upper
row is the economy with rational expectations, the lower row the one with learners.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 1.** Ramsey policy and the Taylor rule from the 2022Q2 peak, balanced weights</figcaption>
<div class="hl-chart" data-chart="ramsey"></div>
<p class="hl-figure__note" markdown>No shocks after 2022Q2. The RE panels use model-consistent RE agents, the benchmark for optimal policy.</p>
</figure>

In both economies the planner accepts a slower fall in inflation in exchange for a much smaller output
gap. What differs is the path of the interest rate. Under RE a moderate rate is enough, since agents
believe the promise of future policy. Learners do not react to promises, only to outcomes, so the
planner raises the rate sharply at the start, to nearly 11% in 2022Q3 against about 3% under the rule, and
brings it back within a year.

How much this is worth depends on the weights. Figure 2 compares the loss under the rule and under Ramsey
policy for all four sets.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 2.** Discounted loss under the Taylor rule and under Ramsey policy</figcaption>
<div class="hl-chart" data-chart="losses"></div>
<p class="hl-figure__note" markdown>Loss over 80 quarters. Levels are comparable within a set of weights, not across sets.</p>
</figure>

Ramsey policy cuts the loss by roughly half under both expectation regimes and all four sets of weights.
The gain with learners is largest when the output gap has a high weight.

!!! warning "What the RE benchmark is"
    Anchored RE agents keep forecasting as if the Taylor rule were in place, also under a Ramsey plan.
    The RE runs above therefore use model-consistent RE agents. The learning runs keep anchored RE
    agents, so their Ramsey loss is not a clean measure of the gain from optimal policy
    ([Monetary policy](../options/policy.md#anchored-re-agents-and-ramsey-policy)).

The numbers behind the two figures are below: the loss, with the ratio of Ramsey policy to the rule, and
averages over 2022Q3-2026Q2 with balanced weights.

<div class="numbers" markdown>

| Weights | RE rule | RE Ramsey | Ratio | Learning rule | Learning Ramsey | Ratio |
|---|---:|---:|---:|---:|---:|---:|
| balanced | 230.1 | 127.7 | 0.56 | 359.4 | 184.5 | 0.51 |
| hawk (low weight on the output gap) | 104.9 | 51.5 | 0.49 | 175.4 | 94.6 | 0.54 |
| dove (high weight on the output gap) | 386.6 | 196.2 | 0.51 | 589.4 | 234.2 | 0.40 |
| smooth (weight on rate changes) | 232.2 | 129.6 | 0.56 | 364.6 | 201.0 | 0.55 |

</div>

<div class="numbers" markdown>

| | RE rule | RE Ramsey | Learning rule | Learning Ramsey |
|---|---:|---:|---:|---:|
| Inflation (%) | 2.14 | 3.39 | 2.69 | 4.24 |
| Output gap (%) | −2.79 | −0.86 | −4.08 | −0.77 |
| Policy rate (%) | 4.17 | 4.08 | 4.75 | 5.47 |

</div>

With learners the planner treats the current beliefs and shares as permanent and re-optimizes every
quarter, honoring past commitments. Each run also writes `results/<id>/loss.csv` with the contribution of
each target.

## The loss

Every run of a model package with a policy section reports a discounted loss with the
weights of `policy.loss`:

\[
L = \sum_{h=1}^{H} \delta^{h}\left(\hat\pi_h^2 + \lambda_y x_h^2 + \lambda_r \hat r_h^2
+ \lambda_{\Delta r}(\Delta \hat r_h)^2\right),
\]

where for the Smets and Wouters (2007) model (SW07) \(\hat\pi = 4\pi\) and \(\hat r = 4r\) are
annualized deviations from the steady state, \(x = y - y^f\) is the output gap and
\(\delta = \bar\beta\gamma\) is the discount of the SW07 Phillips curve. The targets come from
`spec.policy.targets` in `models/sw07/model_spec.m`:

```matlab
spec.policy = struct( ...
    'instrument', 'r', ...
    'rule_label', 'Monetary policy rule, Taylor rule on the output gap y-yf', ...
    'targets', struct('pinf', '4*pinf', 'ygap', 'y - yf', 'r', '4*r', 'dr', '4*(r - r{-1})'), ...
    'discount', '$cbetabar$*$cgamma$');
```

## Scenario files

`scenarios/sw07/app4_ramsey/` has 14 files. The rule runs report the loss over 80 quarters
(the forecast continued with zero shocks):

```matlab
function cfg = a4_rule_re()
cfg = a1_re();
cfg.id = 'a4_rule_re';
cfg.policy.loss_horizon = 80;
cfg.expectations.re_info = 'current';   % Ramsey policy needs period-t RE information
end
```

Every app-4 file sets period-t RE information, the project's only deviation from its
baseline. The Ramsey runs switch the rule off and set the weights:

```matlab
function cfg = a4_ramsey_balanced_re()
cfg = a4_rule_re();
cfg.id = 'a4_ramsey_balanced_re';
cfg.policy.mode = 'ramsey';
cfg.policy.type = 'commitment';
cfg.policy.loss = struct('pinf', 1, 'ygap', 0.5, 'r', 0.1, 'dr', 0);
cfg.compare_with = {'a4_rule_re'};
end
```

| Weight set | `policy.loss` |
|---|---|
| balanced | `struct('pinf', 1, 'ygap', 0.5, 'r', 0.1, 'dr', 0)` |
| hawk | `struct('pinf', 1, 'ygap', 0.1, 'r', 0.1, 'dr', 0)` |
| dove | `struct('pinf', 1, 'ygap', 1, 'r', 0.1, 'dr', 0)` |
| smooth | `struct('pinf', 1, 'ygap', 0.5, 'r', 0.1, 'dr', 0.5)` |

Each weight set has three files: `_re` (anchored RE agents), `_re_mc` (model-consistent RE
agents, `cfg.expectations.re_variant = 'model_consistent'`: the RE Ramsey benchmark) and
`_learn` (copies the policy block of the `_re` file into `a4_rule_learn`).

```matlab
run_applications('app4')      % about 2.5 minutes
```

## Variations

```matlab
% Another weight set
cfg = a4_ramsey_balanced_learn(); cfg.id = 'a4_ramsey_strict_learn';
cfg.policy.loss = struct('pinf', 1, 'ygap', 0.25, 'r', 0.1, 'dr', 0);
hetlearn.run(cfg);

% Another discount factor and the loss over the 16-quarter horizon only
cfg = a4_ramsey_balanced_re_mc(); cfg.id = 'a4_bal_mc_disc';
cfg.policy.discount = 0.99;
cfg.policy.loss_horizon = [];        % [] = forecast.horizon
hetlearn.run(cfg);
```

`policy.loss` is replaced as a whole: a target left out gets weight 0. All options:
[Monetary policy](../options/policy.md).
