function cfg = i1_learn_estimated()
%I1_LEARN_ESTIMATED  Forecast from the 2022Q2 inflation peak at the estimated parameters, switching.
%
%   cfg = i1_learn_estimated()
%   res = hetlearn.run(i1_learn_estimated());
%
%   As i1_re_estimated, with the expectations and the posterior mode of
%   est_ijcb3_learn: rational agents and learners with the estimated gain, memory and
%   intensity of the switching.

cfg = hetlearn.at_estimates(est_ijcb3_learn(), 'estimates/est_ijcb3_learn.csv');
cfg.id = 'i1_learn_estimated';
cfg.title = 'Three-equation model at its estimates: forecast from the 2022Q2 inflation peak, switching';
cfg.description = ['Unconditional forecast from 2022Q2 at the posterior mode of est_ijcb3_learn; rational agents and ' ...
    'learners with endogenous shares.'];
cfg.history.mode = 'kalman';
cfg.compare_with = {'i1_re_estimated'};
end
