# Application 6: the history backed out with the learning model

In the other applications, the history before the forecast starts is the one the rational expectations
(RE) model sees, and the learners learn on it. What history does the learning model itself back out of the
data, and which shocks drove inflation according to each model?
{ .lead }

The same data imply different shocks when some agents learn, because expectations no longer move the way
the RE model says. The toolbox can invert the learning model: each quarter it finds the shocks that
reproduce the data exactly, given the beliefs and shares of that quarter.

## Results

Figure 1 compares the learners' share in the two versions of the history: learning on the states
estimated by the RE model, and learning on the states the learning model backs out itself.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 1.** Learners' share in two versions of the same history</figcaption>
<div class="hl-chart" data-chart="inversion"></div>
<p class="hl-figure__note" markdown>Both runs use the data through 2026Q2.</p>
</figure>

The two histories are close for most of the sample. They separate with the inflation surge: when the learning model
interprets the data, the learners' share rises above 0.8 at the 2022Q2 peak, dips as inflation falls, and
is close to one by 2026Q2.

The shocks differ as well. Figure 2 splits average inflation in 2021-2023, relative to its steady state,
into the contributions of the shocks.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 2.** Contributions to inflation, 2021Q1-2023Q4</figcaption>
<div class="hl-chart" data-chart="decomposition"></div>
<p class="hl-figure__note" markdown>Averages, in percentage points of annualized inflation. Both sets of bars add up to 1.72 points.</p>
</figure>

Both models attribute the surge to price mark-up shocks. The learning model needs almost twice as much of
them, and offsets them with larger negative contributions of productivity and wage mark-up shocks. The
learners' moving means, which are zero by definition under RE, add a small positive amount.

<div class="numbers" markdown>

| | Filtered history (`a6_smooth_learn`) | Inversion (`a6_inv_learn`) |
|---|---:|---:|
| Learners' share, end of 2022Q2 | 0.591 | 0.811 |
| Learners' share, end of 2026Q2 | 0.632 | 0.999 |
| Average share 1966Q1-2026Q2 | 0.523 | 0.558 |

</div>

<div class="numbers" markdown>

| Component | RE smoother | Learning, inversion |
|---|---:|---:|
| Price mark-up | 3.42 | 6.24 |
| Demand | −1.52 | −1.08 |
| Monetary | 0.95 | 0.36 |
| Supply (productivity) | −0.36 | −1.88 |
| Wage mark-up | −0.77 | −2.23 |
| Intercept channel (perceived means) | 0.00 | 0.30 |

</div>

The inversion reproduces the seven observables to numerical precision over 1966Q1-2026Q2. Its price
mark-up shocks differ from the RE-smoothed ones by 1.25 standard deviations (root-mean-square) over the
whole sample and by 2.58 in 2021-2023; the wage mark-up shocks differ by 0.63 and 1.10. The learners'
beliefs over the filtered history are drawn in
[Application 1](app1-peak.md#9-the-learners-over-the-history).

## Three ways to run the history

| Scenario | `history.mode` | What it does |
|---|---|---|
| `a6_smooth_re` | `'re_smoother'` | RE model; states and shocks from the RE smoother. Base of the RE decomposition |
| `a6_smooth_learn` | `'re_smoother'` | Learning on the RE-filtered history to 2026Q2 (the baseline history, as in Application 1) |
| `a6_inv_learn` | `'inversion'` | The learning model backs out the shocks one quarter at a time: observables exogenized, shocks endogenized, beliefs and shares updated on the result |
| `a6_kalman_learn`, `a6_kalman_re` | `'kalman'` | A time-varying Kalman filter of the model in force each quarter, with one-step prediction errors and a log likelihood |

All of them move the origin to the last data quarter, 2026Q2, with a 4-quarter horizon:

```matlab
function cfg = a6_smooth_learn()
cfg = a1_learn();
cfg.id = 'a6_smooth_learn';
cfg.forecast.origin = qq(2026, 2);
cfg.forecast.horizon = 4;
cfg.compare_with = {'a6_smooth_re'};
end

function cfg = a6_inv_learn()
cfg = a6_smooth_learn();
cfg.id = 'a6_inv_learn';
cfg.history.mode = 'inversion';
cfg.history.re_states = 'smoothed';   % required with 'inversion' (it is one-sided already)
cfg.compare_with = {'a6_smooth_learn'};
end

function cfg = a6_kalman_learn()
cfg = a6_smooth_learn();
cfg.id = 'a6_kalman_learn';
cfg.history.mode = 'kalman';
cfg.history.re_states = 'smoothed';   % required with 'kalman'
cfg.compare_with = {'a6_kalman_re'};
end
```

`run_applications('app6')` runs `a6_smooth_re`, `a6_smooth_learn` and `a6_inv_learn`, then
the shock decompositions of inflation and output growth. The Kalman scenarios are run
directly: `hetlearn.run(a6_kalman_re()); hetlearn.run(a6_kalman_learn());`.

## The decompositions

The runner calls `hetlearn.decompose` for each of the three runs with five shock groups:

```matlab
groups = struct('demand', {{'eb', 'eg', 'eqs'}}, 'monetary', {{'em'}}, 'supply', {{'ea'}}, ...
    'price_markup', {{'epinf'}}, 'wage_markup', {{'ew'}});
ids = {'a6_smooth_re', 'a6_smooth_learn', 'a6_inv_learn'};
rng = [qq(1966, 1), qq(2026, 2)];
for i = 1:numel(ids)
    D = hetlearn.decompose(ids{i}, {'pinfobs', 'dy'}, rng, struct('groups', groups));
end
```

Each call writes `results/<id>/decomposition.csv`. RE runs use IRIS contributions; learning
runs use a time-varying decomposition with the model in force each quarter, plus a component
`beliefs_constants` for the moving perceived means. Details: [Shock decompositions](../options/decompositions.md).

## The Kalman history

`history.mode = 'kalman'` filters the data with the model in force each quarter (the beliefs
and shares from the end of the quarter before), so it gives one-step prediction errors and a
log likelihood for the learning model. Over 1966Q1-2026Q2:

| | RE(t-1), `a6_kalman_re` | Learning, `a6_kalman_learn` |
|---|---:|---:|
| One-step root-mean-square error, inflation (% quarter on quarter) | 0.371 | 0.309 |
| Log likelihood | −2182.12 | −1839.75 |

RE(t-1) is the RE model with t-1 information for inflation, the baseline's RE benchmark.

```matlab
res = hetlearn.run(a6_kalman_learn(), 'save', false);
T = hetlearn.engine.kalman_history('rmse', res);    % T.table: RMSE by observable and subsample
```

A saved Kalman run also writes `results/<id>/kalman_errors.csv` (date, number of observables,
log-likelihood contribution, errors, predictions and variances by observable). More in
[History modes](../options/history-modes.md).
