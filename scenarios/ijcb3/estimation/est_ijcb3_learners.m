function cfg = est_ijcb3_learners()
%EST_IJCB3_LEARNERS  Estimation of the three-equation model when every agent learns about inflation.
%
%   cfg = est_ijcb3_learners()
%   est = hetlearn.estimate(est_ijcb3_learners());
%
%   As est_ijcb3_learn, with every agent an adaptive learner in inflation
%   (expectations.mode = 'learning'), so there are no shares and of the learning
%   parameters only the gain is estimated. Expectations of the output gap are
%   rational in all three estimations.

cfg = est_ijcb3_learn();
cfg.id = 'est_ijcb3_learners';
cfg.title = 'Three-equation model, estimated with learners only';
cfg.description = 'Bayesian estimation, US data 1960Q1-2019Q4, priors of Ozden (2025); every agent learns about inflation.';
cfg.expectations.mode = 'learning';
cfg.estimation.params(startsWith(cfg.estimation.params(:, 1), 'switching.'), :) = [];
cfg.estimation.mode.starts = 4;               % all four searches end at the same maximum
cfg.estimation.sampler.draws = 15000;         % two parameters fewer than with switching, and the chains mix faster
end
