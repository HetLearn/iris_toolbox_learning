function cfg = br25_kalman_filter()
%BR25_KALMAN_FILTER  BR portfolio 25: AR(2) learners who update with the Kalman filter (Slobodyan and Wouters 2012).
%
%   cfg = br25_kalman_filter()
%
%   As a1_learn, with rule 25 of the portfolio (docs/USER_GUIDE.md section 7.7):
%   the learners' PLM of inflation is an AR(2) with a constant whose coefficients are believed to
%   move around their initial values (persistence 0.97), and the Kalman filter updates them.
%   Values of beliefs.kf: the defaults, from the paper. The gain options are not used.
%   Writes compare_a1_learn.csv and compare_a1_re.csv.

cfg = a1_learn();
cfg.id = 'br25_kalman_filter';
cfg.title = 'BR 25: AR(2) learners with the Kalman filter';
cfg.description = 'As a1_learn, with an AR(2) PLM of inflation whose coefficients are updated by the Kalman filter.';
cfg.beliefs.plm.default = 'ar2';
cfg.beliefs.update = 'kf';
cfg.compare_with = {'a1_learn', 'a1_re'};
end
