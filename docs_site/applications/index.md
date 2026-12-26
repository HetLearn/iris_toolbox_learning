# Applications

Nine worked examples. Each page starts with a question and its answer, then gives the scenario files and
variations to try.
{ .lead }

Applications 1 to 7 use the Smets and Wouters (2007) model (SW07). They start from the 2022Q2 inflation peak
or run over the full history, in a rational expectations (RE) version and a learning version. They share the
[project baseline](app1-peak.md#3-the-baseline-settings) and differ only in the lines their scenario files
set. [Application 1](app1-peak.md) is the main tutorial and the place to begin. Applications 8 and 9 estimate
two smaller models.

| Application | Question | Time |
|---|---|---|
| [1. Peak forecast](app1-peak.md) | How fast does inflation fall from the peak without new shocks? | 30 s |
| [2. Shock replay](app2-replay.md) | What does the learning economy make of the shocks that the RE model finds in the data? | 10 s |
| [3. Policy deviations](app3-policy.md) | What if the policy rate had been 100 basis points (bp) lower or higher than the Taylor rule says, for a year? | 30 s |
| [4. Ramsey policy](app4-ramsey.md) | What would optimal policy under commitment have done, for four sets of loss weights? | 2.5 min |
| [5. Density forecasts](app5-density.md) | How uncertain is the forecast when mark-up or demand shocks can hit? | 14 min |
| [6. History and decompositions](app6-history.md) | What history does the learning model find in the data, and which shocks drove inflation? | 40 s |
| [7. Further expectation rules](app7-rules.md) | How do thirteen rules from the bounded-rationality literature change Application 1? | 3 min |
| [8. Estimated expectations](app8-estimation.md) | Which expectations do the data prefer when every parameter is estimated? | 0.5 to 19 hours |
| [9. A published posterior](app9-published-posterior.md) | Does the estimation reproduce a posterior computed elsewhere? | 15 min |

Five model variants change one assumption of Application 1. They are described on the option
pages:

| Variant | Change | Page |
|---|---|---|
| `var1_re_variant/v1_mc_learn` | model-consistent instead of anchored RE agents | [RE agents](../options/re-agents.md) |
| `var2_plm/v2_*` | AR(2), AR(1) without constant, regression and VAR(1) perceived laws of motion | [Perceived laws of motion](../options/plm.md) |
| `var3_allvars/v3_*` | learning on all twelve forward-looking variables, under each facility | [Projection facility](../options/projection-facility.md) |
| `var4_gain/v4_*` | constant and decreasing gains against the endogenous gain | [Gains](../options/gains.md) |
| `var5_switching/v5_*` | intensity of choice 0.5 or 2.25, memory 0.75 or 0.95 | [Shares and switching](../options/switching.md) |

The recursive forecast evaluation (`scenarios/sw07/eval/`, group `eval`, about 2.7 hours of
compute) is on the [Forecast evaluation](../options/evaluation.md) page.

## Running them

```matlab
setup_paths
run_applications('app3')              % one group
run_applications({'app1', 'app2'})    % several groups, in this order
run_applications('a5_markup_learn')   % one scenario
run_applications('all')               % every group, about 3 hours
```

Every run writes `results/<id>/` and adds a row to `results/run_log.csv`. A run that fails is
printed, logged as `error` and skipped; the next one runs. `help run_applications` gives the
group table. Application 7 has its own runner, `run_br_app1` ([Application 7](app7-rules.md#running-the-rules)),
and the estimations are calls of `hetlearn.estimate` ([Application 8](app8-estimation.md#running-it)).

| Application | Scenario folder in `scenarios/` | Run with | Main option |
|---|---|---|---|
| 1 | `sw07/app1_peak/` | `app1` | `expectations.mode` |
| 2 | `sw07/app2_replay/` | `app2` | `shocks.source` |
| 3 | `sw07/app3_policy/` | `app3` | `conditions` |
| 4 | `sw07/app4_ramsey/` | `app4` | `policy.*` |
| 5 | `sw07/app5_density/` | `app5` | `density.*` |
| 6 | `sw07/app6_history/` | `app6` | `history.mode`, `hetlearn.decompose` |
| 7 | `sw07/br_portfolio/` | `run_br_app1('run')` | `expectations.types`, `.transforms`, `beliefs.update`, `switching.rule` |
| 8 | `ijcb3/estimation/` | `hetlearn.estimate` | `estimation.*` |
| 9 | `as07/estimation/` | `hetlearn.estimate` | `estimation.*` |

## Results used on these pages

The numbers on the application pages come from the summary tables of the baseline run
(`results/summary_v3/`), those of Application 7 from `results/br_portfolio/`, and those of Applications 8
and 9 from the results folders of their scenarios. Inflation, output and consumption growth are in % quarter
on quarter, annualized, the policy rate in % a year, differences in percentage points (pp).

## Checks and reproduction

The summary script `results/summary_v3/build_summary_v3.m` checks the application runs and
writes every check, with its tolerance, to `results/summary_v3/checks_v3.txt`. For
Application 1:

- The RE run `a1_re` equals a hand-written RE version of SW07 with t-1 information
  (`tests/models/sw07_re_lagged_pinf.model`), filtered and simulated on its own, to 1.7e-12.
  That model was also checked against Dynare.
- In every forecast quarter of `a1_learn` the share in force equals the share computed at the
  end of the quarter before, so the projection facility never kept the shares.
- Every run completed, and the facility acted in no Application 1 run.

The checks on the other applications are stated on their pages. To reproduce every result:

```matlab
run_applications('all')                         % every group; about 3 hours, mostly the evaluation
run('results/summary_v3/build_summary_v3.m')    % summary tables and checks, about 3 minutes
```

The summary script needs the results of all these groups, not only `app1`, and stops with a list of the
runs that are missing. Application 7 has its own tables, `run_br_app1('csv')` and
`run_br_portfolio('csv')`.
