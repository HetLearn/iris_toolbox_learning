function cfg = est_as07_re()
%EST_AS07_RE  Estimation of the An-Schorfheide model as in Herbst and Schorfheide (2016), rational expectations.
%
%   cfg = est_as07_re()
%   est = hetlearn.estimate(est_as07_re());
%
%   A replication, to check hetlearn.estimate against a known posterior: the data
%   (us.txt, 80 quarters), the priors (Mfiles/prior.m) and the fixed measurement
%   errors (Mfiles/sysmat.m) of the replication code of Herbst and Schorfheide,
%   "Bayesian Estimation of DSGE Models", chapter 4.
%
%   What agrees (tests/test_estimation.m): the log likelihood at the published
%   parameter values, the log posterior density stored by the authors at each of
%   their 250 draws (Matfiles/mhdraws.mat), and the posterior mode that they store
%   (Matfiles/MH_candidate.mat). The posterior means differ from the table printed
%   in the book for the technology shock; see models/as07/README.md, "Estimation".
%
%   The code has no presample: the filter and the likelihood start in 1983Q1.

cfg = struct();
cfg.id = 'est_as07_re';
cfg.title = 'An-Schorfheide model, estimated with rational expectations';
cfg.description = 'Replication of the posterior of Herbst and Schorfheide (2016), US data 1983Q1-2002Q4.';
cfg.model = 'as07';
cfg.model_params = '';                        % the package's values: start of the search, measurement errors
cfg.expectations.mode = 'rational';
cfg.expectations.re_info = 'current';
cfg.estimation.database = 'data/as07_hs2016.csv';
cfg.estimation.sample = [qq(1983, 1), qq(2002, 4)];
cfg.estimation.presample = 0;
%    name         prior              mean  sd        (uniform: ends; inv_gamma_scale: scale, degrees of freedom)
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
