function cfg = i1_re_estimated()
%I1_RE_ESTIMATED  Forecast from the 2022Q2 inflation peak at the estimated parameters, rational expectations.
%
%   cfg = i1_re_estimated()
%   res = hetlearn.run(i1_re_estimated());
%
%   The forecast of i1_re (no shocks after 2022Q2, 16 quarters) with the posterior mode
%   of est_ijcb3_re, read from models/ijcb3/estimates/est_ijcb3_re.csv. The history is
%   the one that the likelihood sees, history.mode = 'kalman', so the forecast starts
%   from the state that the estimated model finds with the data up to 2022Q2. The
%   parameters were estimated on data up to 2019Q4.
%
%   After an estimation of one's own, 'est_ijcb3_re' in place of the csv file reads
%   results/est_ijcb3_re/ (help hetlearn.at_estimates).

cfg = hetlearn.at_estimates(est_ijcb3_re(), 'estimates/est_ijcb3_re.csv');
cfg.id = 'i1_re_estimated';
cfg.title = 'Three-equation model at its estimates: forecast from the 2022Q2 inflation peak, rational expectations';
cfg.description = 'Unconditional forecast from 2022Q2 at the posterior mode of est_ijcb3_re; all agents rational.';
cfg.history.mode = 'kalman';
end
