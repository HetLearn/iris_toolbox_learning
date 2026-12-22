# Application 9: a published posterior, reproduced

Does `hetlearn.estimate` find the posterior it should? Herbst and Schorfheide (2016) estimate the small
New Keynesian model of An and Schorfheide (2007) on US data and publish their code and its output, so an
estimation can be checked against numbers computed elsewhere.
{ .lead }

The scenario `est_as07_re` repeats their exercise: the same model, the same 80 quarters of data from
1983Q1, the same priors and the same fixed measurement errors. All agents have rational expectations
(RE), so this application says nothing about learning. It tests the parts that every estimation shares:
priors, likelihood, search and sampler.

## Results

Three comparisons with the authors' files come first, because they do not depend on random numbers.

| Quantity | Comparison |
|---|---|
| Log posterior density at the 250 parameter draws stored by the authors | equal at every draw, to within 1e-11 |
| Log likelihood at the published parameter values | −315.9156 in both |
| Posterior mode | the search ends at the mode stored by the authors |

Model, data, priors and filter are therefore the same as in the published code, and the search finds the
same maximum. Figure 1 adds the chains: the posterior density of each parameter, its prior, and the
interval printed in the authors' table.

<figure class="hl-figure" markdown>
<figcaption markdown>**Figure 1.** Posterior densities and the published intervals</figcaption>
<div class="hl-chart" data-chart="published"></div>
<p class="hl-figure__note" markdown>US data 1983Q1-2002Q4. Four chains of 20,000 draws, half of them discarded. The published intervals are from the table of posterior estimates in the slides of Herbst and Schorfheide (2016), chapter 4.</p>
</figure>

For most parameters the published interval covers roughly the same range as the density. The technology
shock is the exception: in the table it is larger and less persistent than in the chains. The authors' own files
agree with the chains. The mode stored with their code has a standard deviation of 0.19 for this shock,
outside the interval of 0.26 to 0.36 in the table. The table and the posted code therefore do not
describe the same posterior, and the files do not say why.

The package `models/as07/` keeps the published values, because the forecasts that use it are meant for
the model as published.

## The estimation scenario

```matlab
function cfg = est_as07_re()
cfg = struct();
cfg.id = 'est_as07_re';
cfg.model = 'as07';
cfg.model_params = '';                  % start values, measurement errors
cfg.expectations.mode = 'rational';
cfg.expectations.re_info = 'current';
cfg.estimation.database = 'data/as07_hs2016.csv';
cfg.estimation.sample = [qq(1983, 1), qq(2002, 4)];
cfg.estimation.presample = 0;
cfg.estimation.params = {
    'tau',        'gamma',           2,    0.5
    'kappa',      'uniform',         0,    1
    'psi1',       'gamma',           1.5,  0.25
    'psi2',       'gamma',           0.5,  0.25
    'rA',         'gamma',           0.5,  0.5
    'piA',        'gamma',           7,    2
    'gammaQ',     'normal',          0.4,  0.2
    'rho_r',      'uniform',         0,    1
    'rho_g',      'uniform',         0,    1
    'rho_z',      'uniform',         0,    1
    'std_eps_r',  'inv_gamma_scale', 0.4,  4
    'std_eps_g',  'inv_gamma_scale', 1,    4
    'std_eps_z',  'inv_gamma_scale', 0.5,  4};
cfg.estimation.sampler.draws = 20000;
cfg.estimation.sampler.chains = 4;
cfg.estimation.sampler.seed = 1;
end
```

`estimation.database` names the authors' data file, converted without changing a number. Their filter
has no presample, so the likelihood starts with the first quarter. The measurement errors are not in the
table: they are fixed, at the values of the package.

## A mode at a bound

The slope of the Phillips curve, `kappa`, has a uniform prior between 0 and 1, and the posterior density
still rises at 1. The search therefore ends at the bound, and the summary says so. There is a slope at
such a point and no curvature, so the other parameters get standard deviations from the Hessian,
`kappa` gets none, and there is no Laplace approximation of the marginal likelihood. The chains are not
affected: their draws stay below 1, and the marginal likelihood comes from the draws.

A density that piles up at the end of its prior, as in the second panel of Figure 1, usually says more
about the prior than about the parameter. Here it is part of the published specification.

## Running it

```matlab
setup_paths
est = hetlearn.estimate(est_as07_re()); % about 15 minutes
hetlearn.plot_estimates(est);
est.params                              % priors, mode, mean, interval
```

The checks in the first table are part of the test suite: `test_estimation('packages')`.

### References

- An, S. and F. Schorfheide (2007). Bayesian analysis of DSGE models. *Econometric Reviews* 26(2-4),
  113-172.
- Herbst, E. and F. Schorfheide (2016). *Bayesian Estimation of DSGE Models*. Princeton University Press.
  Code and slides: <https://web.sas.upenn.edu/schorf/companion-web-site-bayesian-estimation-of-dsge-models/>.
