function cfg = br27_model_averaging()
%BR27_MODEL_AVERAGING  BR portfolio 27: Bayesian averaging over the RE forecast and the AR(1) forecast (Evans, Honkapohja, Sargent and Williams 2013).
%
%   cfg = br27_model_averaging()
%
%   As a1_learn, with rule 27 of the portfolio (docs/USER_GUIDE.md section 7.7):
%   the weights of the two forecasts are the probabilities that Bayes' rule gives them after
%   every quarter's forecast errors, from one half each, in place of the shares of the discrete choice.
%   The weights move to 0 or 1 in long samples; with all weight on the learners a PLM that is explosive
%   would drive the economy, so the learned PLM is kept stationary (projection.facility = 'plm_alm').
%   Writes compare_a1_learn.csv and compare_a1_re.csv.

cfg = a1_learn();
cfg.id = 'br27_model_averaging';
cfg.title = 'BR 27: Bayesian averaging of the RE and the AR(1) forecast';
cfg.description = 'As a1_learn, with weights from Bayes'' rule on the RE forecast and the learned AR(1) forecast of inflation.';
cfg.switching.rule = 'bayes';
cfg.projection.facility = 'plm_alm';
cfg.compare_with = {'a1_learn', 'a1_re'};
end
