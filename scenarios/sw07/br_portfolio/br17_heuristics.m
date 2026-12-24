function cfg = br17_heuristics()
%BR17_HEURISTICS  BR portfolio 17: four heuristics (Anufriev and Hommes 2012; Assenza, Heemeijer, Hommes and Massaro 2021).
%
%   cfg = br17_heuristics()
%
%   As a1_learn, with rule 17 of the portfolio (docs/USER_GUIDE.md section 7.7):
%   four rules in place of RE agents and learners, adaptive expectations (ADA), weak and
%   strong trend following (WTR, STR), and anchoring and adjustment (LAA), whose anchor
%   is the average of inflation so far. Coefficients and switching as in the laboratory
%   economies for inflation of Assenza et al.: fitness from the score 100/(1 + |error|), intensity of
%   choice 0.4 on fitness that is not normalized (0.4/(1 - 0.7) here), memory 0.7, and 90 percent of the
%   agents keep their rule in a quarter. Errors are in percent per quarter.
%   Writes compare_a1_learn.csv and compare_a1_re.csv.

cfg = a1_learn();
cfg.id = 'br17_heuristics';
cfg.title = 'BR 17: four heuristics in place of RE agents and learners';
cfg.description = 'As a1_learn, with inflation forecast by adaptive expectations, weak and strong trend following, and anchoring and adjustment.';
cfg.expectations.types = {struct('name', 'ADA', 'kind', 'rule', 'rule', '0.65*x{-1} + 0.35*self{-1}'), ...
    struct('name', 'WTR', 'kind', 'rule', 'rule', 'x{-1} + 0.4*(x{-1} - x{-2})'), ...
    struct('name', 'STR', 'kind', 'rule', 'rule', 'x{-1} + 1.3*(x{-1} - x{-2})'), ...
    struct('name', 'LAA', 'kind', 'rule', 'rule', '0.5*(mean + x{-1}) + (x{-1} - x{-2})', ...
        'gain', struct('rule', 'decreasing'))};
cfg.switching.performance = 'score';
cfg.switching.intensity = 0.4/(1 - 0.7);
cfg.switching.memory = 0.7;
cfg.switching.inertia = 0.9;
cfg.compare_with = {'a1_learn', 'a1_re'};
end
