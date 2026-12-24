function cfg = br20_sample_autocorrelation()
%BR20_SAMPLE_AUTOCORRELATION  BR portfolio 20: sample autocorrelation learning (Hommes and Zhu 2014; Hommes, Mavromatis, Ozden and Zhu 2023).
%
%   cfg = br20_sample_autocorrelation()
%
%   As a1_learn, with rule 20 of the portfolio (docs/USER_GUIDE.md section 7.7):
%   the AR(1) learners use the sample mean and the first-order sample autocorrelation of
%   inflation in place of least-squares coefficients, with the baseline's endogenous gain.
%   Writes compare_a1_learn.csv and compare_a1_re.csv.

cfg = a1_learn();
cfg.id = 'br20_sample_autocorrelation';
cfg.title = 'BR 20: sample autocorrelation learning';
cfg.description = 'As a1_learn, with the learners'' AR(1) beliefs from the sample mean and the sample autocorrelation of inflation.';
cfg.beliefs.update = 'sac';
cfg.compare_with = {'a1_learn', 'a1_re'};
end
