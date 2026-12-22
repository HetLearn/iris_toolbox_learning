# Application 3: policy 100 basis points looser or tighter than the rule

From the 2022Q2 peak, the central bank keeps the policy rate 100 basis points (bp) a year below or above
what its Taylor rule prescribes, for four quarters. How do inflation and output respond, and does
learning make looser and tighter policy asymmetric?
{ .lead }

## Results

The figure shows the effect of the deviation: each scenario minus the forecast of
[Application 1](app1-peak.md) with the same expectations. The upper lines for inflation belong to looser
policy, the lower lines to tighter policy.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 1.** Effect of a policy rate 100 bp a year off the rule, 2022Q3-2023Q2</figcaption>
<div class="hl-chart" data-chart="policy" data-panels="inflation growth"></div>
<p class="hl-figure__note" markdown>Deviations from Application 1. Looser policy raises inflation and, during the four quarters, output growth.</p>
</figure>

Learning delays the response of inflation and makes it slightly larger. Under rational expectations (RE)
the effect of looser policy peaks at 0.67 percentage points (pp) in 2023Q3; with learners it starts
smaller, because they react only to inflation they have already seen, and peaks at 0.72 pp two quarters
later. Output growth responds almost in the same way in both economies.

Under RE the model is linear, so looser and tighter policy are exact mirror images. With learners the
size of the response depends on their beliefs and share, and these move with inflation. Figure 2 looks
for the asymmetry this creates.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 2.** Learners' share and the asymmetry of the inflation response</figcaption>
<div class="hl-chart" data-chart="policy" data-panels="share asymmetry"></div>
<p class="hl-figure__note" markdown>Right panel: the effect of looser policy plus the effect of tighter policy, on a much finer scale than Figure 1.</p>
</figure>

Looser policy keeps inflation high, the learners' forecasts do better, and their share rises; tighter
policy lowers it. The resulting asymmetry in inflation is small, about 2% of the effect itself. The table
gives the largest effects.

<div class="numbers" markdown>

| Variable | Statistic | RE, looser | Learning, looser | Learning, tighter | Looser + tighter |
|---|---|---:|---:|---:|---:|
| Inflation | largest effect | +0.666 (2023Q3) | +0.717 (2024Q1) | −0.730 (2024Q1) | −0.0138 (2023Q4) |
| | average effect | +0.366 | +0.413 | −0.415 | −0.0015 |
| Output growth | largest effect | +1.322 (2023Q2) | +1.382 (2023Q2) | −1.380 (2023Q2) | +0.0065 (2024Q2) |
| Policy rate | largest effect | −1.735 (2023Q2) | −1.817 (2023Q2) | +1.815 (2023Q2) | −0.0099 (2024Q2) |
| Learners' share in force | largest effect | | +0.0244 (2024Q3) | −0.0295 (2024Q2) | −0.0053 (2024Q2) |

</div>

Effects are in pp of annualized rates, the share as a fraction. The effect on the policy rate includes the
rule's own response to the higher or lower inflation.

## How the deviation is set: a condition

The policy rule of the Smets and Wouters (2007) model (SW07) is `r = (rule terms) + ms`, where
`ms` is the AR(1) monetary shock process driven by the shock `em`. The scenario puts `ms` on a
path and lets `em` adjust each quarter to deliver it:

```matlab
function cfg = a3_loose_re()
cfg = a1_re();
cfg.id = 'a3_loose_re';
cfg.title = 'App 3: policy 100 bp looser than the Taylor rule in 2022Q3-2023Q2, rational expectations';
cfg.conditions = struct('variable', 'ms', 'shock', 'em', ...
    'dates', [qq(2022, 3), qq(2023, 2)], 'values', -0.25, ...
    'type', 'delta', 'reference', 'self');
cfg.compare_with = {'a1_re'};
end
```

- `type = 'delta'` with `reference = 'self'`: `ms` is held 0.25 below its path in the same
  scenario without the condition. The model is in percent per quarter, so 0.25 is 100 bp a
  year.
- `dates` with two elements is read as a range: 2022Q3 to 2023Q2.
- `em` is endogenized quarter by quarter, so the deviation surprises agents every quarter.

The tighter scenario changes only the sign; the learning scenarios copy the condition:

```matlab
function cfg = a3_tight_re()
cfg = a3_loose_re();
cfg.id = 'a3_tight_re';
cfg.conditions.values = 0.25;
end

function cfg = a3_loose_learn()
cfg = a1_learn();
c = a3_loose_re();
cfg.id = 'a3_loose_learn';
cfg.conditions = c.conditions;          % the same condition as the RE run
cfg.compare_with = {'a1_learn'};
end

function cfg = a3_tight_learn()
cfg = a3_loose_learn();
cfg.id = 'a3_tight_learn';
cfg.conditions.values = 0.25;
end
```

```matlab
run_applications('app3')
```

## Variations

```matlab
% 50 bp a year instead of 100 bp
cfg = a3_loose_learn(); cfg.id = 'a3_loose50_learn'; cfg.conditions.values = -0.125;
hetlearn.run(cfg);

% Put the observed policy rate itself on a path (level condition, % per quarter)
cfg = a1_learn(); cfg.id = 'a3_path_learn';
cfg.conditions = struct('variable', 'robs', 'shock', 'em', ...
    'dates', qq(2022, 3):qq(2023, 2), 'values', [0.5 0.8 1.1 1.2], ...
    'type', 'level', 'reference', 'self');
hetlearn.run(cfg);
```

More on conditions: [Forecasts, shocks and conditions](../options/forecasts-conditions.md#conditions).
