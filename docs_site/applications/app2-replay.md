# Application 2: replay of the RE-smoothed shocks

The smoother of the rational expectations (RE) model says which shocks hit the US economy between
2022Q3 and 2026Q2. What happens when the same shocks, quarter by quarter, hit an economy with learners?
{ .lead }

Under rational expectations the replay must give back the data, because the shocks were estimated with
that model. This is a check on the machinery. With learners the same shocks meet different expectations,
and the result is a different history.

## Results

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 1.** The shocks of 2022Q3-2026Q2 replayed in both economies</figcaption>
<div class="hl-chart" data-chart="replay"></div>
<p class="hl-figure__note" markdown>The replay under rational expectations lies on top of the data.</p>
</figure>

The RE replay reproduces all seven observables to numerical precision. In the learning economy inflation
comes down later and stays above the data in every quarter: it averages 4.64% over the four years against
3.21% in the data. The gap opens at once, peaks at 2.8 percentage points in 2022Q4, and is
concentrated in the first year. The policy rate follows inflation up, by nearly two percentage points in
2023.

The shocks that bring inflation down under rational expectations are therefore not enough when learners
extrapolate the surge. If learners are part of the economy, the shocks that produced the data must have
been different ones. [Application 6](app6-history.md) backs them out with the learning model.

## Scenario files

`scenarios/sw07/app2_replay/`:

```matlab
function cfg = a2_re()
cfg = a1_re();
cfg.id = 'a2_re';
cfg.title = 'App 2: replay of the RE-smoothed shocks 2022Q3-2026Q2, rational expectations';
cfg.shocks.source = 'smoothed';      % the RE-smoothed shocks over the horizon
end

function cfg = a2_learn()
cfg = a1_learn();
cfg.id = 'a2_learn';
cfg.title = 'App 2: replay of the RE-smoothed shocks 2022Q3-2026Q2, learning on inflation';
cfg.shocks.source = 'smoothed';
cfg.compare_with = {'a2_re'};
end
```

`shocks.source = 'smoothed'` takes the shocks of the RE smoother over `shocks.range` (default
`[]`, the whole horizon). Every shock is unanticipated: each quarter is a new one-quarter
simulation with the beliefs and shares of that quarter.

```matlab
run_applications('app2')
```

## Variations

```matlab
% Replay without the monetary policy shocks
cfg = a2_learn(); cfg.id = 'a2_learn_nom'; cfg.shocks.exclude = {'em'};
hetlearn.run(cfg);

% Replay only the first year of shocks, zero shocks afterwards
cfg = a2_learn(); cfg.id = 'a2_learn_1y'; cfg.shocks.range = qq(2022, 3):qq(2023, 2);
hetlearn.run(cfg);

% Replay plus an extra monetary shock of 0.25 (model units) in 2022Q3
cfg = a2_learn(); cfg.id = 'a2_learn_em'; cfg.shocks.add = {{'em', qq(2022, 3), 0.25}};
hetlearn.run(cfg);
```

All shock options are on [Forecasts, shocks and conditions](../options/forecasts-conditions.md).
