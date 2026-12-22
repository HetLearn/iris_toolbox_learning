function cfg = est_ijcb3_re()
%EST_IJCB3_RE  Estimation of the three-equation model with rational expectations.
%
%   cfg = est_ijcb3_re()
%   est = hetlearn.estimate(est_ijcb3_re());
%
%   Model, data and settings are those of i1_re (forecast from the 2022Q2 inflation
%   peak); this file adds the parameters to estimate. est_ijcb3_learners and
%   est_ijcb3_learn inherit from it and change the expectations only, so that the
%   three marginal likelihoods can be compared (hetlearn.compare_estimates).
%
%   Priors: Ozden (2025), International Journal of Central Banking 21(1), Table C.1.
%   For rho_r this is the table's Beta(0.5, 0.2); the text of the paper mentions
%   Beta(0.75, 0.1). beta is fixed at 0.99, as in the paper.
%
%   Unlike in the paper the trends of inflation and the interest rate are not
%   estimated. They are set to the sample means, which is also where rational
%   expectations put them. The paper has survey expectations among its data; without
%   them the learners' own intercept takes over part of the trends' role, and a search
%   with uniform priors on [0, 2] ended with trend inflation above 7 percent a year.
%
%   Data: 1957Q1-2019Q4. The first 12 quarters start the filter (and learning, in the
%   other two files), the likelihood starts in 1960Q1, as in the paper. The federal
%   funds rate is missing in the quarters at the effective lower bound (2009Q1-2015Q4).
%   The paper also has a second policy regime at the lower bound, which this package
%   does not have, so its marginal likelihoods cannot be compared with the ones here.
%
%   The posterior has more than one maximum: persistent inflation can come from a
%   persistent cost-push shock (rho_pi) or from indexation (iota_p). Ten searches from
%   different points find both, and the one with the persistent shock is higher.

cfg = i1_re();
cfg.id = 'est_ijcb3_re';
cfg.title = 'Three-equation model, estimated with rational expectations';
cfg.description = 'Bayesian estimation, US data 1960Q1-2019Q4, priors of Ozden (2025).';
cfg.param_values = struct('pi_bar', 0.905, 'r_bar_T', 1.409);    % sample means 1960Q1-2019Q4, % per quarter
cfg.estimation.sample = [qq(1957, 1), qq(2019, 4)];
cfg.estimation.presample = 12;
%    name            prior        mean    sd      lower  upper
cfg.estimation.params = {
    'kappa',         'beta',      0.05,   0.025,  [],    []
    'tau',           'gamma',     2,      0.5,    [],    []
    'iota_y',        'beta',      0.25,   0.1,    [],    []
    'iota_p',        'beta',      0.25,   0.1,    [],    []
    'phi_pi',        'gamma',     1.5,    0.25,   1,     []
    'phi_y',         'gamma',     0.25,   0.1,    [],    []
    'phi_dy',        'gamma',     0.25,   0.1,    [],    []
    'rho_y',         'beta',      0.5,    0.2,    [],    []
    'rho_pi',        'beta',      0.5,    0.2,    [],    []
    'rho_r',         'beta',      0.5,    0.2,    [],    []
    'std_eps_y',     'inv_gamma', 0.1,    2,      [],    []
    'std_eps_pinf',  'inv_gamma', 0.1,    2,      [],    []
    'std_eps_r',     'inv_gamma', 0.1,    2,      [],    []};
cfg.estimation.mode.starts = 10;              % the package's values, then draws from the prior
cfg.estimation.mode.seed = 1;
cfg.estimation.sampler.draws = 20000;
cfg.estimation.sampler.chains = 4;
cfg.estimation.sampler.seed = 1;
end
