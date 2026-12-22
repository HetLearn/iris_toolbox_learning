function cfg = i1_learners_estimated()
%I1_LEARNERS_ESTIMATED  Forecast from the 2022Q2 inflation peak at the estimated parameters, learners only.
%
%   cfg = i1_learners_estimated()
%   res = hetlearn.run(i1_learners_estimated());
%
%   As i1_re_estimated, with the expectations and the posterior mode of
%   est_ijcb3_learners: every agent learns about inflation, with the estimated gain.

cfg = hetlearn.at_estimates(est_ijcb3_learners(), 'estimates/est_ijcb3_learners.csv');
cfg.id = 'i1_learners_estimated';
cfg.title = 'Three-equation model at its estimates: forecast from the 2022Q2 inflation peak, learners only';
cfg.description = 'Unconditional forecast from 2022Q2 at the posterior mode of est_ijcb3_learners; every agent learns about inflation.';
cfg.history.mode = 'kalman';
cfg.compare_with = {'i1_re_estimated'};
end
