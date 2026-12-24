function cfg = br01_level_k()
%BR01_LEVEL_K  BR portfolio 1: level-k agents, levels 1 to 3 on a learned mean (Evans, Gibbs and McGough 2025).
%
%   cfg = br01_level_k()
%
%   As a1_learn, with rule 1 of the portfolio (docs/USER_GUIDE.md section 7.7):
%   level 0 (L0) forecasts the mean of inflation that it has learned, with the
%   baseline's endogenous gain; an agent of level k forecasts with the law of motion of the
%   economy in which everybody is of level k - 1, computed again every quarter
%   (L1, L2, L3). They switch among each other and the RE agents as in the baseline,
%   from equal shares. The replicator dynamic of the paper is not used.
%   Writes compare_a1_learn.csv and compare_a1_re.csv.

cfg = a1_learn();
cfg.id = 'br01_level_k';
cfg.title = 'BR 1: level-k agents, levels 1 to 3 on a learned mean';
cfg.description = 'As a1_learn, with inflation forecast by RE agents, a learned mean (level 0) and levels 1 to 3 on it; five-way switching from equal shares.';
cfg.expectations.types = {struct('name', 'RE', 'kind', 're'), struct('name', 'L0', 'kind', 'rule', 'rule', 'mean'), ...
    struct('name', 'L1', 'kind', 'level', 'base', 'L0', 'k', 1), ...
    struct('name', 'L2', 'kind', 'level', 'base', 'L0', 'k', 2), ...
    struct('name', 'L3', 'kind', 'level', 'base', 'L0', 'k', 3)};
cfg.compare_with = {'a1_learn', 'a1_re'};
end
