# Estimation

`hetlearn.estimate` estimates parameters of a scenario by Bayesian methods. They can be parameters of
the model, standard deviations of its shocks, and numbers among the learning options, such as the gain
or the intensity of choice. The output is the posterior mode, posterior draws from Markov chains and
the marginal likelihood, with which models that differ in their expectations can be compared.

Two applications use it: [three kinds of expectations on the same data](../applications/app8-estimation.md)
and [a published posterior, reproduced](../applications/app9-published-posterior.md).

## An estimation scenario

An estimation needs an ordinary scenario plus the option block `estimation`. The block says which
quarters to use, which parameters to estimate and what is known about them beforehand.

```matlab
cfg = i1_learn();                       % rational agents and learners
cfg.id = 'my_estimation';
cfg.estimation.sample = [qq(1957, 1), qq(2019, 4)];
cfg.estimation.presample = 12;          % the likelihood starts in 1960Q1
%    name          prior        mean    sd      lower  upper
cfg.estimation.params = {
    'kappa',       'beta',      0.05,   0.025,  [],    []
    'std_eps_r',   'inv_gamma', 0.1,    2,      [],    []
    'gain.value',  'gamma',     0.035,  0.015,  0,     1};
est = hetlearn.estimate(cfg);           % writes results/my_estimation/
```

A row holds a name, a prior with its two numbers, bounds and a start value; the last three can be left
out. A name is a parameter of the model file, `std_<shock>`, or the path of a number in the options, for
example `'gain.value'` or `'switching.intensity'`. Numbers in `gain`, `switching` (with `switching.bayes`),
`shares`, `beliefs.kf`, `beliefs.social` and `expectations.transforms` can be estimated, the settings of a single agent type
cannot. Everything else in the scenario stays as it is: the
model, the parameters that are not estimated, and who has which expectations.

| `prior` | Its two numbers | Values |
|---|---|---|
| `'normal'` | mean, standard deviation | all |
| `'gamma'` | mean, standard deviation | above 0 |
| `'beta'` | mean, standard deviation | between 0 and 1 |
| `'inv_gamma'` | mean, standard deviation (may be `Inf`) | above 0 |
| `'inv_gamma_scale'` | scale, degrees of freedom | above 0; the form of An and Schorfheide (2007) |
| `'uniform'` | lower end, upper end | between the ends |

These are the priors of Dynare with the same parameters, except that `'uniform'` takes the two ends.
Bounds cut the prior off, and the density is rescaled so that it still integrates to one.

One parameter that is not estimated can be changed without a new parameter file:
`cfg.param_values.kappa = 0.05`.

## What the likelihood measures

The likelihood is built from one-quarter-ahead prediction errors. In each quarter the model is solved
with the beliefs and shares formed up to the quarter before, a Kalman filter predicts the data and is
updated with them, and the agents learn from the result. This is the filter of the
[Kalman history](history-modes.md#kalman-a-time-varying-kalman-filter-of-the-learning-model). Under
rational expectations nothing changes from quarter to quarter and the filter is the usual one.

Learning starts after the presample, from the beliefs that the rational expectations (RE) model implies
at the parameter values being tried. [Two other starts](initial-beliefs.md#the-methods) can be used:
`beliefs.init.method = 'equilibrium'`, beliefs that reproduce themselves, and `'presample'`, regressions
on the filtered values of the presample, which then has to be long. Missing data are allowed, except that the first and the last
quarter need at least one observation.

Two features come from learning:

- **Jumps.** When the [projection facility](projection-facility.md) stops an unstable belief, the beliefs
  go back one step. Whether it acts in a quarter depends on the parameters, so the likelihood jumps
  where that changes. The search and the second derivatives take this into account.
- **Speed.** The model is solved once per quarter of the sample for every parameter value. A solver of
  its own replaces IRIS for these solutions and gives the same result to rounding error.

[Social learning](gains.md#social-learning) can be estimated with very many agents, `beliefs.social.agents = Inf`,
the default. With simulated agents a small change of a parameter lets other agents win the comparisons, so
the likelihood jumps everywhere, and the search and the Hessian are not reliable (warning
`hetlearn:estimate:agents`). The options are `beliefs.social.size` (or `.by_var.<x>`), `.memory` and
`.probability`. Size and probability cannot be told apart, so one of them stays fixed.

Nonlinear models, Ramsey policy and `beliefs.init.method = 'training_ols'` are not supported.

## The three steps

**The posterior mode** is found by a quasi-Newton search. With `estimation.mode.starts` above one, more
searches start from draws of the prior. Searches that end at different heights mean that the posterior
has several maxima: the best is taken, and more starts are advisable. `est.mode.searches` lists them.

**The Hessian** at the mode gives standard deviations and the Laplace approximation of the marginal
likelihood. If it is not positive definite, the output names the combination of parameters that the
data and the priors leave open, there is no Laplace approximation, and no chains are run. With learning
the mode often lies right at a jump of the likelihood. The Hessian then describes the smooth side of the
mode, and the marginal likelihood comes from the chains only.

**The chains** draw from the posterior with a random-walk Metropolis-Hastings sampler. They start at
different points around the mode, and the size and direction of their steps are adjusted during the burn-in
only. By default there are none: `estimation.sampler.draws` turns them on. The output reports R-hat, which
should be close to one, and the effective number of draws for every parameter.

| Option | Default | Meaning |
|---|---|---|
| `estimation.params` | `{}` | The parameters, one row each; required |
| `estimation.sample` | `[]` | First and last quarter; `[]` = the filter range of the package |
| `estimation.presample` | 4 | Quarters that start the filter and are left out of the likelihood |
| `estimation.database` | `''` | Another data file in the package folder |
| `estimation.mode.starts` | 1 | Number of searches |
| `estimation.mode.max_iter` | 300 | Most iterations of a search |
| `estimation.mode.tol` | 1e-5 | Improvement of the log posterior at which a search ends |
| `estimation.sampler.draws` | 0 | Draws per chain, burn-in included; 0 = mode and Hessian only |
| `estimation.sampler.chains`, `.burn` | 4, 0.5 | Number of chains, share of draws discarded |
| `estimation.sampler.acceptance` | 0.33 | Acceptance rate that the step size aims for |
| `estimation.mode.seed`, `estimation.sampler.seed` | 0, 0 | Random numbers |

## Using the estimates

```matlab
c = hetlearn.at_estimates(cfg, est);    % the scenario at the mode
c.id = 'my_estimation_forecast';
res = hetlearn.run(c);

hetlearn.plot_estimates(est);           % prior and posterior densities
T = hetlearn.compare_estimates({'est_ijcb3_re', 'est_ijcb3_learn'});
```

`hetlearn.at_estimates` takes the output of an estimation, its id or a saved `estimates.csv`, and with
`'at', 'mean'` the posterior means. `hetlearn.compare_estimates` lists marginal likelihoods. It stops when
two estimations do not have the same data and quarters, since they cannot be compared then.

The estimated model's own view of the past is the Kalman history. A run with
`cfg.history.mode = 'kalman'` at the estimates repeats the history of the estimation, quarter by quarter,
and the forecast continues from there: `hetlearn.at_estimates` lets the filter and the learning start in
the quarters in which they started in the estimation. An estimation with a data file of its own
(`estimation.database`) is the exception, because runs read the file of the package.

Results are in `results/<id>/`: `estimates.csv` has one row per parameter with prior, mode, mean and 90%
interval, `estimation_loglik.csv` the likelihood by quarter, `estimation_densities.csv` the curves for
figures, `estimation.txt` a summary and `estimation.mat` everything.

## Long estimations

With learning, an evaluation of the likelihood takes a few tenths of a second for the three-equation
model and about a second for the Smets and Wouters (2007) model, so an estimation takes hours or days.
Every piece is saved as it goes, and an interrupted call continues where it stopped. A call computes on
one processor core. To use more of them, run the pieces side by side in separate MATLAB sessions:

```matlab
hetlearn.estimate(cfg, 'part', 'search', 'number', 2)  % one per session
hetlearn.estimate(cfg, 'part', 'hessian')              % after the searches
hetlearn.estimate(cfg, 'part', 'chain', 'number', 3)   % one per session
est = hetlearn.estimate(cfg);                          % puts all together
```

The draws are the same whether the chains run in one session or in several. A change of the model, the
data or the priors starts the work again, and `'redo', true` does so in any case.

The equations are in the section on estimation of the [technical appendix](../reference/technical-appendix.md),
every check and error in section 8 of the
[user guide](https://github.com/HetLearn/iris_toolbox_learning/blob/main/docs/USER_GUIDE.md#8-estimation).
