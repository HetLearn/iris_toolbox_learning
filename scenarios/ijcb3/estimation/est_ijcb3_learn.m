function cfg = est_ijcb3_learn()
%EST_IJCB3_LEARN  Estimation of the three-equation model with switching between rational agents and learners.
%
%   cfg = est_ijcb3_learn()
%   est = hetlearn.estimate(est_ijcb3_learn());
%
%   As est_ijcb3_re, with the expectations of i1_learn: inflation expectations are a
%   mix of anchored rational agents and adaptive learners with an AR(1) rule, whose
%   shares respond to past forecast errors. Three learning parameters are estimated
%   along with the 13 parameters of the model, with the priors of Ozden (2025),
%   Table C.1: the gain, and memory and intensity of the switching. The learners
%   start in 1960Q1, at the end of the presample, from the moments of the rational
%   expectations model at the same parameters, with half of the agents.

cfg = est_ijcb3_re();
c = i1_learn();
cfg.id = 'est_ijcb3_learn';
cfg.title = 'Three-equation model, estimated with switching between rational agents and learners';
cfg.description = ['Bayesian estimation, US data 1960Q1-2019Q4, priors of Ozden (2025); inflation expectations of ' ...
    'anchored rational agents and AR(1) learners with endogenous shares.'];
cfg.expectations = c.expectations;
cfg.gain = c.gain;                            % start values: the published estimates
cfg.switching = c.switching;
cfg.estimation.params(end+1:end+3, :) = {
    'gain.value',           'gamma', 0.035, 0.015, 0,  1
    'switching.memory',     'beta',  0.5,   0.2,   [], []
    'switching.intensity',  'gamma', 5,     2,     [], []};
cfg.estimation.mode.starts = 8;
cfg.estimation.sampler.draws = 30000;         % a few tenths of a second each: the model is solved once per quarter
end
