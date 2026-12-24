function R = test_heuristics(part)
%TEST_HEURISTICS  Rules with own past forecasts and learned means, options by type, inertia, scores and
%                 Bayesian weights (docs/USER_GUIDE.md sections 7.1 and 7.2).
%
%   R = test_heuristics()        every part
%   R = test_heuristics(part)    'published' | 'toy' | 'types' | 'bayes' (or a cellstr of them)
%
%   Published results: the agents are the engine (hetlearn.engine.ntypes, update_learning), the economy is in the test
%   H1   Anufriev and Hommes (2012, Knowledge Engineering Review 27(2)): four heuristics in an asset market with
%        robot traders, three groups of the experiment, without noise: prices and shares of an independent program
%   H2   the same with the noise of the experiment: the curves of Figure 1 of the paper
%   H3   Assenza, Heemeijer, Hommes and Massaro (2021, Journal of Monetary Economics 117), Figures 3 and 4: the
%        weights of the four rules, separately for inflation and the output gap, from the data of two economies
%   H4   the roots of the market with one rule or all four (Anufriev and Hommes 2012, eq. 13)
%   H5   the roots of the New Keynesian model with one rule for everybody (Assenza et al., appendix F)
%   Toy New Keynesian model (tests/toy_nk)
%   H6   four heuristics with inertia and squared errors: every forecast, mean, fitness and share of the run =
%        formulas written out here; aggregate expectations and the IS curve in the forecast
%   H7   the same with the RE type, scores and a rule that uses its last two forecasts
%   H8   the same in history.mode = 'kalman'; the log likelihood of hetlearn.estimate = the one of the run
%   H12  runs that start from a stored state: density draws and shock decomposition = direct runs
%   Options by type
%   H9   three PLM types with their own PLM, update and gain = the runs in which all learners have these options
%   H10  learned means (the rule 'mean' and the 're_mean' type) with the Kalman filter = scalar recursions written out here; their
%        start from the quarters before learning = the average of the filtered data
%   H11  own past forecasts and a learned mean under a forecast transform: the rule goes on from its own forecast before the
%        transform; fitness, shares and the aggregate use the transformed one
%   H13  every updating rule, rule term and level type in the toy economy and in the same economy with other means of its
%        variables: forecasts and paths move by the means, shares stay; with both kinds of shares, on the smoothed and on the
%        Kalman history, and in a forecast without a history of learning
%   Bayesian weights
%   B1   one step with forgetting: numbers for Raftery, Karny and Ettler (2010), eqs. 17-20; weights after many quarters =
%        discounted sums of log densities (eq. 26)
%   B2   the density = a Student t written out here, which integrates to one; the variance follows the errors; collinear errors
%        are an error
%   B3   Evans, Honkapohja, Sargent and Williams (2013), Table 1: how often the model with drifting or with
%        constant coefficients wins, by the feedback from forecasts to prices
%   B4   toy runs with separate and with common weights: shares = an independent calculation from the recorded forecasts;
%        the first variance = the one of the RE forecast errors
%   B5   the same in history.mode = 'kalman'; the log likelihood of hetlearn.estimate = the one of the run, with
%        switching.bayes.forgetting and .prior_obs as estimated options
%   B6   density draws and shock decomposition with Bayesian weights = direct runs

if nargin < 1 || isempty(part)
    part = {'published', 'toy', 'types', 'bayes'};
end
part = cellstr(part);
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, 'scenarios'));
R = struct('name', {}, 'pass', {}, 'msg', {});
if any(strcmp(part, 'published'))
    R = published(R, here);
end
if any(strcmp(part, 'toy'))
    R = toy(R, here);
end
if any(strcmp(part, 'types'))
    R = types(R, here);
end
if any(strcmp(part, 'bayes'))
    R = bayes(R, here);
end
end


% =========================================================================================
function R = published(R, here)
% prices and shares of an independent program for the market without noise: columns groups 2, 1 and 7
tP = [2 3 4 5 6 10 20 30 50];
P = [51.964697 56.270716 53.016592; 53.104476 57.756069 58.268360; 53.958028 58.641415 63.362870
    54.598020 59.088661 67.916349; 55.086806 59.225638 71.356211; 56.287631 58.471060 67.443958
    57.833825 58.688096 69.684395; 58.547815 58.752910 68.552210; 58.891131 58.917965 60.094116];
tN = [4 10 50];
N = cat(3, [.226344 .328549 .191947 .253160; .128238 .273450 .414825 .183487; .299269 .307551 .313075 .080105], ...
    [.135007 .319990 .382524 .162480; .077448 .279832 .481742 .160979; .252433 .258497 .262493 .226578], ...
    [0 .153000 .693998 .153002; 0 .081313 .837376 .081311; 0 .001202 .023108 .975689]);
start = [49 50.5; 51 54; 44 48];
n0 = [.25 .35 .15 .25; .15 .35 .35 .15; 0 .17 .66 .17];
nm = 'heur H1: asset market with four heuristics, no noise: prices and shares of an independent program';
try
    dp = 0;
    dn = 0;
    for g = 1:3
        [p, n] = market(start(g, :), n0(g, :), zeros(50, 1), here);
        dp = max([dp; abs(p(tP + 1) - P(:, g))]);
        dn = max([dn; reshape(abs(n(tN + 1, :) - N(:, :, g)), [], 1)]);
    end
    R = add(R, nm, dp < 1e-6 && dn < 1e-6, sprintf('largest difference: prices %.2g, shares %.2g', dp, dn));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'heur H2: asset market with the noise of the experiments: the curves of Figure 1 of Anufriev and Hommes (2012)';
try
    e = [0; -0.467; 0.580; -0.233; -0.647; -0.628; -0.596; -0.109; -0.205; 0.110; 0.217; 0.079; 0.124; 0.607; 0.363
        0.055; -0.766; -0.766; 0.175; 0.824; -0.659; -0.033; 0.227; -0.190; 0.252; -0.206; 0.500; -0.568; -0.855; 0.217
        -0.776; 0.631; 0.179; 0.378; 0.100; -0.352; -0.302; 0.178; -0.776; -0.576; 0.909; -0.152; -0.268; 0.756; -0.181
        0.059; -0.782; 0.170; 0.760; 0.023];                                    % t = 1..50, read from the figure (0.01)
    F = figure1();
    d = zeros(1, 3);
    p = cell(1, 3);
    n = cell(1, 3);
    for g = 1:3
        [p{g}, n{g}] = market(start(g, :), n0(g, :), e, here);
        d(g) = max(abs(p{g} - F(:, g)));
    end
    % statements in the text, p. 262
    text = all(n{2}(41:51, 4) > 0.7) && all(n{3}(31:46, 4) > 0.8) && all(n{1}(14:24, 3) > max(n{1}(14:24, [1 2 4]), [], 2));
    R = add(R, nm, all(d < 0.03) && text, sprintf('largest distance to the curves %.3f, %.3f, %.3f; dominant rules as in the text %d', d, text));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'heur H3: weights of four heuristics given the data of two economies: Figures 3 and 4 of Assenza et al. (2021)';
try
    [D, tW, W] = laboratory();
    d = zeros(1, 4);
    sq = zeros(1, 4);
    for g = 1:2
        n = weights_given_data(D(:, :, g), 'score', here);
        m = weights_given_data(D(:, :, g), 'squared_error', here);
        for v = 1:2
            q = 2*(g - 1) + v;
            d(q) = max(reshape(abs(n(tW, :, v) - W(:, :, q)), [], 1));
            sq(q) = max(reshape(abs(m(tW, :, v) - W(:, :, q)), [], 1));
        end
    end
    R = add(R, nm, all(d < 0.01) && all(sq > 0.2), sprintf(['largest difference %.4f, %.4f, %.4f, %.4f; with squared errors instead of ' ...
        'scores %.2f, %.2f, %.2f, %.2f'], d, sq));
catch err
    R = add(R, nm, false, where(err));
end

r = four_rules();
nm = 'heur H4: roots of the asset market with one rule or four (Anufriev and Hommes 2012, eq. 13)';
try
    c = struct('id', 'heur_market', 'model', fullfile(here, 'models', 'asset_market'), 'model_params', '');
    c.expectations = struct('variables', {{'p'}}, 'types', {[r(1:3), {struct('name', 'AA', 'kind', 'rule', 'rule', '30 + 1.5*x{-1} - x{-2}')}]});
    names = {'ADA', 'WTR', 'STR', 'AA'};
    want = [0.969048 0.918643 1.112697 0.975900 0.689214];
    [top, explosive, e] = roots_of(c, {'p'}, names, [eye(4); ones(1, 4)/4]);
    d = max(abs(top - want));
    d4 = max(min(abs(e - [0.473668, 0.634594 + 0.268898i, 0.634594 - 0.268898i]), [], 1));
    R = add(R, nm, d < 1e-6 && d4 < 1e-6 && isequal(explosive, want > 1), sprintf(['largest difference of the moduli %.2g, of the three ' ...
        'roots with four rules %.2g; explosive cases found %d'], d, d4, isequal(explosive, want > 1)));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'heur H5: roots of the New Keynesian model with one rule for everybody (Assenza et al. 2021, appendix F)';
try
    c = struct('id', 'heur_nk', 'model', fullfile(here, 'models', 'nk3eq'), 'model_params', '');
    c.expectations = struct('variables', {{'y', 'pi'}}, 'types', {r});
    want = [0.996820 0.990230 0.877644; 0.991829 0.974773 0.845222; 1.270676 1.183537 1.366424; 0.997551 0.992456 1.041414
        0.693435 0.692871 0.858078];
    fpi = [1.005 1.015 1.5];
    d = 0;
    found = true;
    for j = 1:3
        [top, explosive] = roots_of(c, {'y', 'pi'}, {'ADA', 'WTR', 'STR', 'LAA'}, [eye(4); ones(1, 4)/4], struct('fpi', fpi(j)));
        d = max([d, abs(top - want(:, j)')]);
        found = found && isequal(explosive, want(:, j)' > 1);
    end
    R = add(R, nm, d < 1e-6 && found, sprintf('largest difference of the moduli %.2g over 15 cases; explosive cases found %d', d, found));
catch err
    R = add(R, nm, false, where(err));
end
end


function r = four_rules()
% adaptive expectations, weak and strong trend following, learning and anchoring; the average of LAA starts with two data points
T = @(n, e) struct('name', n, 'kind', 'rule', 'rule', e);
r = {T('ADA', '0.65*x{-1} + 0.35*self{-1}'), T('WTR', 'x{-1} + 0.4*(x{-1} - x{-2})'), ...
    T('STR', 'x{-1} + 1.3*(x{-1} - x{-2})'), T('LAA', '0.5*(mean + x{-1}) + (x{-1} - x{-2})')};
r{4}.gain = struct('rule', 'decreasing', 'decreasing', struct('t0', 1));
end


function [ctx, S] = agents(c)
% the agents of a scenario in their initial state, without data
o = hetlearn.load_options(c);
spec = hetlearn.load_spec(o.model);
[m, info] = hetlearn.load_model(spec, o);
ctx = struct('opts', o, 'spec', spec, 'info', info, 'sys', info.sys, 'learnVars', {info.learnVars});
[S, ctx] = hetlearn.engine.state_init(ctx, m, []);
for g = 1:numel(S.U)
    S.U{g}(:) = 0;                               % the papers start with equal fitness whatever the shares
end
end


function [p, n] = market(p01, n0, e, here)
% prices p_0..p_50 and shares in force (rows t + 1; ADA, WTR, STR, LAA)
c = struct('id', 'heur_market', 'model', fullfile(here, 'models', 'asset_market'), 'model_params', '');
c.expectations = struct('mode', 'switching', 'variables', {{'p'}}, 'types', {four_rules()});
c.switching = struct('intensity', 0.4/(1 - 0.7), 'memory', 0.7, 'inertia', 0.9);
c.shares.init = struct('ADA', n0(1), 'WTR', n0(2), 'STR', n0(3), 'LAA', n0(4));
c.beliefs.init = struct('method', 'user', 'values', struct('p__LAA', struct('alpha', mean(p01))));
c.projection.facility = 'none';
[ctx, S] = agents(c);
d = struct('p', [p01(:); NaN(49, 1)], 'p_exp1_ADA', [NaN; p01(1); NaN(49, 1)], 'p_exp1_RE', zeros(51, 1));
n = NaN(51, 4);
for t = 2:50
    getVal = @(name, j) d.(name)(t + 1 + j);
    [F, X] = hetlearn.engine.ntypes('forecasts', ctx, S, getVal, 'history', t);
    n(t + 1, :) = S.n{1};
    f = [F.p.ADA, F.p.WTR, F.p.STR, F.p.LAA];
    robots = 1 - exp(-abs(d.p(t) - 60)/200);
    d.p(t + 1) = ((1 - robots)*(f*S.n{1}') + robots*60 + 3 + e(t))/1.05;
    getVal = @(name, j) d.(name)(t + 1 + j);
    S = hetlearn.engine.update_learning(ctx, S, t, getVal, F, X, t == 2, []);
end
p = d.p;
end


function n = weights_given_data(D, performance, here)
% weights in force n(t, rule, variable) of ADA, WTR, STR, LAA for the data D = [pi y] of an economy
c = struct('id', 'heur_weights', 'model', fullfile(here, 'models', 'nk3eq'), 'model_params', '');
c.expectations = struct('mode', 'switching', 'variables', {{'pi', 'y'}}, 'types', {four_rules()});
c.switching = struct('intensity', 0.4/(1 - 0.7), 'memory', 0.7, 'inertia', 0.9, 'performance', performance);
c.beliefs.init = struct('method', 'user', 'values', struct('pi__LAA', struct('alpha', mean(D(1:2, 1))), ...
    'y__LAA', struct('alpha', mean(D(1:2, 2)))));
c.projection.facility = 'none';
[ctx, S] = agents(c);
T = size(D, 1);
z = zeros(T, 1);                                 % the first forecast of ADA is zero, as in the figures
d = struct('pi', D(:, 1), 'y', D(:, 2), 'pi_exp1_ADA', z, 'y_exp1_ADA', z, 'pi_exp1_RE', z, 'y_exp1_RE', z);
n = NaN(T, 4, 2);
for t = 3:T
    for v = 1:2
        n(t, :, v) = S.n{ctx.groupOf.(ctx.learnVars{v})};
    end
    getVal = @(name, j) d.(name)(t + j);
    [F, X] = hetlearn.engine.ntypes('forecasts', ctx, S, getVal, 'history', t);
    S = hetlearn.engine.update_learning(ctx, S, t, getVal, F, X, t == 3, []);
end
if strcmp(ctx.learnVars{1}, 'y')
    n = n(:, :, [2 1]);
end
end


function [top, explosive, e] = roots_of(c, vars, names, shares, params)
% largest modulus of the roots of the solved model for every row of shares; e: the finite roots of the last row
if nargin < 5
    params = struct();
end
o = hetlearn.load_options(c);
spec = hetlearn.load_spec(o.model);
[m, info] = hetlearn.load_model(spec, o);
m = assign(m, params);
top = zeros(1, size(shares, 1));
explosive = false(1, size(shares, 1));
for i = 1:size(shares, 1)
    for v = vars
        for k = info.nt.names
            m.(['n_' k{1} '_' v{1}]) = sum(shares(i, strcmp(names, k{1})));
        end
    end
    [ms, ok, ~, si] = hetlearn.engine.solve_model(m, spec);
    explosive(i) = ~ok || si.backward;
    e = eig(ms);
    e = reshape(e(abs(e) < 1e6), [], 1);                   % the leads of the RE type give infinite ones
    top(i) = max(abs(e));
end
end


% =========================================================================================
function R = toy(R, here)
base = toy_base(here);
lv = {'y', 'pie'};
run = @(c) hetlearn.run(c, 'save', false, 'quiet', true);

nm = ['heur H6: toy, four heuristics, inertia, squared errors: forecasts, means, fitness and shares = formulas; ' ...
    'aggregates and the IS curve in the forecast'];
try
    c = base;
    c.id = 'heur_four';
    c.expectations.types = four_rules();
    c.switching = struct('intensity', 0.4/(1 - 0.7), 'memory', 0.7, 'inertia', 0.9);
    res = run(c);
    H = rule_history(c);
    d = [0 0 0 0 0];
    for v = lv
        d = max(d, check_types(res, H, v{1}));
    end
    s = check_forecast(res, lv);
    moved = max(abs(res.learning.pie.n_LAA(res.dates.record) - 0.25));
    R = add(R, nm, all([d s] < 1e-10) && moved > 0.1 && height(res.events) == 0, sprintf(['largest difference: forecasts %.2g, means ' ...
        '%.2g, fitness %.2g, shares %.2g, rule in the databank %.2g, aggregates %.2g, IS curve %.2g; largest move of a share %.2f'], ...
        d, s, moved));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'heur H7: toy, RE and heuristics together, scores, a rule with its last two forecasts';
try
    c = base;
    c.id = 'heur_score';
    r = four_rules();
    c.expectations.types = [{struct('name', 'RE', 'kind', 're')}, r([1 3 4]), ...
        {struct('name', 'TWO', 'kind', 'rule', 'rule', '0.5*x{-1} + 0.3*self{-1} + 0.2*self{-2}')}];
    c.switching = struct('intensity', 0.05, 'memory', 0.5, 'inertia', 0.6, 'performance', 'score');
    res = run(c);
    H = rule_history(c);
    d = [0 0 0 0 0];
    for v = lv
        d = max(d, check_types(res, H, v{1}));
    end
    s = check_forecast(res, lv);
    c.switching.performance = 'squared_error';
    r2 = run(c);
    other = max(abs(res.learning.pie.n_RE(res.dates.record) - r2.learning.pie.n_RE(res.dates.record)));
    R = add(R, nm, all([d s] < 1e-10) && other > 0.01, sprintf(['largest difference: forecasts %.2g, means %.2g, fitness %.2g, shares ' ...
        '%.2g, databank %.2g, aggregates %.2g, IS curve %.2g; squared errors change the share of RE by up to %.2f'], d, s, other));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'heur H8: toy, history.mode = kalman with the four heuristics: the same formulas on the filtered data';
try
    c = base;
    c.id = 'heur_kalman';
    c.history = struct('mode', 'kalman');
    c.expectations.types = four_rules();
    c.switching = struct('intensity', 0.4/(1 - 0.7), 'memory', 0.7, 'inertia', 0.9);
    res = run(c);
    d = [0 0 0 0 0];
    for v = lv
        d = max(d, check_types(res, [], v{1}));
    end
    s = check_forecast(res, lv);
    R = add(R, nm, all([d s] < 1e-9) && isfinite(res.kalman.loglik), sprintf(['largest difference: forecasts %.2g, means %.2g, fitness ' ...
        '%.2g, shares %.2g, aggregates %.2g, IS curve %.2g; log likelihood %.3f'], d(1:4), s, res.kalman.loglik));
catch err
    R = add(R, nm, false, where(err));
end

for w = {'the four heuristics', 'RE and learners, whose inertia is zero in the scenario'}
nm = ['heur H8: toy, log likelihood of hetlearn.estimate with ' w{1} ' = the one of hetlearn.run (< 1e-7)'];
try
    s = RandStream('mt19937ar', 'Seed', 5);
    c = struct('id', 'heur_estimation', 'model', fullfile(here, 'toy_nk'), 'model_params', '');
    if startsWith(w{1}, 'the')
        c.expectations = struct('mode', 'switching', 'variables', {{'y', 'pie'}}, 'types', {four_rules()});
        c.switching = struct('intensity', 0.4/(1 - 0.7), 'memory', 0.7, 'inertia', 0.9);
    else
        c.expectations = struct('mode', 'switching', 'variables', {{'y', 'pie'}});
        c.switching = struct('intensity', 1, 'memory', 0.7);
        c.gain = struct('rule', 'constant', 'value', 0.05);
    end
    c.estimation.sample = [qq(2000, 1), qq(2029, 4)];
    c.estimation.presample = 4;
    c.estimation.params = {
        'kap',                 'gamma',     0.05, 0.02, [], [], []
        'std_e_u',             'inv_gamma', 0.5,  2,    [], [], []
        'switching.intensity', 'gamma',     1.3,  0.5,  0,  [], []
        'switching.inertia',   'beta',      0.8,  0.1,  0,  1,  []};
    E = hetlearn.estimation.problem(c);
    d = 0;
    for k = 1:3
        x = near_start(E, s, 0.6);
        [ll, out] = hetlearn.estimation.likelihood(E, x);
        assert(isempty(out.reason), out.reason);
        d = max(d, abs(ll - run_loglik(c, E, x)));
    end
    moves = true;
    for q = 3:4
        x1 = x;
        x1(q) = (x(q) + E.start(q))/2 + 0.05*(E.start(q) == x(q));
        moves = moves && abs(hetlearn.estimation.likelihood(E, x1) - ll) > 1e-6;
    end
    R = add(R, nm, d < 1e-7 && moves, sprintf('largest difference %.2g; log likelihood %.3f; intensity and inertia matter %d', d, ll, moves));
catch err
    R = add(R, nm, false, where(err));
end
end

nm = 'heur H12: toy, four heuristics in density draws and in the shock decomposition = direct runs';
try
    c = base;
    c.id = 'heur_stages';
    c.expectations.types = four_rules();
    c.switching = struct('intensity', 0.4/(1 - 0.7), 'memory', 0.7, 'inertia', 0.9, 'performance', 'score');
    c.projection.facility = 'alm';                         % a draw may end with too many trend followers
    [d, t] = stage_checks(c, {'density', 'decompose'});
    R = add(R, nm, all(d < 1e-10), ['largest difference: ' t]);
catch err
    R = add(R, nm, false, where(err));
end
end


function c = toy_base(here)
toyDir = fullfile(here, 'toy_nk');
if exist(fullfile(toyDir, 'data', 'nk3_database.csv'), 'file') ~= 2
    addpath(toyDir);
    build_toy_database();
end
c = struct('model', toyDir);
c.forecast = struct('origin', qq(2020, 4), 'horizon', 12);
c.expectations = struct('mode', 'switching', 'variables', {{'y', 'pie'}});
c.projection.facility = 'none';
hz = qq(2021, 1):qq(2023, 4);
rs = RandStream('mt19937ar', 'Seed', 21);
c.shocks.add = {{'e_g', hz, randn(rs, 12, 1)}, {'e_u', hz, 0.5*randn(rs, 12, 1)}};
end


function H = rule_history(c)
% the smoothed history, in which every rule runs from the first quarter of the filter on
o = hetlearn.load_options(c);
H = hetlearn.re_filter(hetlearn.load_spec(o.model), o);
H = H.smooth;
end


function d = check_types(res, H, x)
% [forecasts, means, fitness, shares, databank]: distance of the recorded series from formulas on the paths
o = res.cfg;
p = res.paths.(x);
L = res.learning.(x);
rd = res.dates.record;
types = o.expectations.types;
sw = o.switching;
N = numel(types);
d = zeros(1, 5);
n = ones(1, N)/N;
U = zeros(1, N);
f = NaN(1, N);                                             % forecasts made in the last quarter
own = NaN(2, N);                                           % own forecasts one and two quarters ago
mean0 = 0;                                                 % the steady state of the toy model
upd = 0;
if ~isempty(H)                                             % the rule in the databank: its recursion from the first quarter on
    q = H.(x).Start + 5 : rd(1);
    h = H.([x '_exp1_ADA']);
    d(5) = max(abs(h(q) - 0.65*H.(x)(q - 1) - 0.35*h(q - 1)));
end
for j = 1:numel(rd)
    t = rd(j);
    fnew = NaN(1, N);
    for k = 1:N
        nm = types(k).name;
        if j == 1 && any(strcmp(nm, {'ADA', 'TWO'}))       % before the first quarter: the databank
            if isempty(H)
                own(:, k) = NaN;
            else
                h = H.([x '_exp1_' nm]);
                own(:, k) = [h(t - 1); h(t - 2)];
            end
        end
        switch nm
            case 'ADA'
                fnew(k) = 0.65*p(t - 1) + 0.35*own(1, k);
            case 'WTR'
                fnew(k) = 1.4*p(t - 1) - 0.4*p(t - 2);
            case 'STR'
                fnew(k) = 2.3*p(t - 1) - 1.3*p(t - 2);
            case 'LAA'
                fnew(k) = 0.5*mean0 + 1.5*p(t - 1) - p(t - 2);
            case 'TWO'
                fnew(k) = 0.5*p(t - 1) + 0.3*own(1, k) + 0.2*own(2, k);
            case 'RE'
                fnew(k) = L.f_RE(t);
        end
        if isnan(fnew(k))                                  % no databank here: the recorded one starts the recursion
            fnew(k) = L.(['f_' nm])(t);
        end
        d(1) = max(d(1), abs(L.(['f_' nm])(t) - fnew(k)));
    end
    if j > 1
        e = p(t) - f;
        if strcmp(sw.performance, 'score')
            g = 100./(1 + abs(e));
        else
            g = -e.^2;
        end
        U = sw.memory*U + (1 - sw.memory)*g;
        w = exp(sw.intensity*(U - max(U)));
        n = sw.inertia*n + (1 - sw.inertia)*w/sum(w);
    end
    upd = upd + 1;
    mean0 = mean0 + (p(t) - mean0)/(upd + 2);              % decreasing gain with t0 = 1
    d(2) = max(d(2), abs(res.learning.([x '__LAA']).(['alpha_' x '__LAA'])(t) - mean0));
    for k = 1:N
        d(3) = max(d(3), abs(L.(['U_' types(k).name])(t) - U(k)));
        d(4) = max(d(4), abs(L.(['n_' types(k).name])(t) - n(k)));
    end
    own = [fnew; own(1, :)];
    f = fnew;
end
end


function s = check_forecast(res, lv)
% [aggregates, IS curve]: the forecast quarters satisfy sum of shares times forecasts, and the IS curve of the toy model
hz = res.dates.horizon;
P = res.paths;
s = [0 0];
for v = lv
    a = 0;
    L = res.learning.(v{1});
    for k = {res.cfg.expectations.types.name}
        nmod = L.(['n_model_' k{1}])(hz);
        s(1) = max([s(1); abs(nmod - L.(['n_' k{1}])(hz - 1))]);
        a = a + nmod.*L.(['f_' k{1}])(hz);
    end
    s(1) = max([s(1); abs(a - P.([v{1} '_exp1'])(hz))]);
end
if numel(lv) < 2
    return
end
q = nk3_values();
is = P.y(hz) - (P.y_exp1(hz)/(1 + q.h) + q.h/(1 + q.h)*P.y(hz - 1) ...
    - (1 - q.h)/(q.sig*(1 + q.h))*(P.r(hz) - P.pie_exp1(hz)) + P.g(hz));
s(2) = max(abs(is));
end


function q = nk3_values()
back = cd(fullfile(fileparts(mfilename('fullpath')), 'toy_nk'));
q = nk3_params();
cd(back);
end


function x = near_start(E, s, w)
% a random point around the start values with a likelihood; w in units of the priors' scale
for k = 1:100
    x = E.start + w*E.scale.*(2*rand(s, numel(E.start), 1) - 1);
    if all(x > E.lower & x < E.upper) && isfinite(hetlearn.estimation.likelihood(E, x))
        return
    end
end
error('test:near_start', 'no point with a likelihood');
end


function l = run_loglik(c, E, x)
% log likelihood of a run of hetlearn.run with the Kalman history at the parameter values x
c = rmfield(c, 'estimation');
c.id = 'heur_run';
c = hetlearn.estimation.apply(c, E.par, x);
c.history = struct('mode', 'kalman');
c.beliefs.init.date = E.loglik_start;
c.forecast = struct('origin', E.last, 'horizon', 1);
r = hetlearn.run(c, 'save', false, 'quiet', true);
in = double(r.kalman.dates) >= double(E.loglik_start) - 1e-6 & double(r.kalman.dates) <= double(E.last) + 1e-6;
l = sum(r.kalman.llt(in));
end


% =========================================================================================
function R = types(R, here)
nm = 'heur H9: toy, options by type: least squares AR(1), Kalman filter AR(2) and SAC types = the runs in which all learners are such';
try
    base = toy_base(here);
    base.gain = struct('rule', 'constant', 'value', 0.02);
    run = @(c) hetlearn.run(c, 'save', false, 'quiet', true);
    T = @(varargin) struct(varargin{:});
    c = base;
    c.id = 'heur_types';
    c.expectations.types = {T('name', 'RE', 'kind', 're'), T('name', 'LS', 'kind', 'plm'), ...
        T('name', 'KF', 'kind', 'plm', 'plm', 'ar2', 'update', 'kf'), ...
        T('name', 'SA', 'kind', 'plm', 'update', 'sac', 'gain', T('value', 0.06))};
    res = run(c);
    one = {'LS', 'ar1', 'rls', 0.02; 'KF', 'ar2', 'kf', 0.02; 'SA', 'ar1', 'sac', 0.06};
    q = res.dates.init_date : res.dates.origin;
    d = zeros(1, 3);
    moved = zeros(1, 3);
    for i = 1:3
        c = base;
        c.id = ['heur_one_' one{i, 1}];
        c.beliefs.plm.default = one{i, 2};
        c.beliefs.update = one{i, 3};
        c.gain.value = one{i, 4};
        r1 = run(c);
        for v = {'y', 'pie'}
            A = r1.learning.(v{1});
            B = res.learning.([v{1} '__' one{i, 1}]);
            for p = A.params
                a = A.(p{1})(q);
                d(i) = max([d(i); abs(a - B.([p{1} '__' one{i, 1}])(q))]);
                moved(i) = max([moved(i); abs(a - a(1))]);
            end
            d(i) = max([d(i); abs(A.fBR(q) - res.learning.(v{1}).(['f_' one{i, 1}])(q))]);
        end
    end
    s = check_forecast(res, {'y', 'pie'});
    n = res.learning.pie;
    total = max(abs(n.n_RE(q) + n.n_LS(q) + n.n_KF(q) + n.n_SA(q) - 1));
    R = add(R, nm, all(d < 1e-12) && all(moved > 0.01) && all(s < 1e-10) && total < 1e-14, sprintf(['largest difference: least squares ' ...
        '%.2g, Kalman filter %.2g, SAC %.2g; the coefficients move by %.2g, %.2g, %.2g; aggregates %.2g'], d, moved, s(1)));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'heur H10: toy, learned means with the Kalman filter = scalar recursions; their start from the quarters before learning';
try
    c = toy_base(here);
    c.id = 'heur_means';
    c.expectations.variables = {'pie'};
    c.expectations.types = {T('name', 'RE', 'kind', 're'), T('name', 'MN', 'kind', 'rule', 'rule', 'mean', 'update', 'kf'), ...
        T('name', 'IO', 'kind', 're_mean', 'update', 'kf')};
    c.beliefs.kf = struct('rho', 0.9, 'sigma_v', 0.02, 'sigma_0', 0.2);
    res = run(c);
    rd = res.dates.record;
    o = res.cfg.beliefs.kf;
    p = res.paths.pie;
    mn = res.learning.pie__MN.alpha_pie__MN;
    io = res.learning.pie_feRE__IO.alpha_pie_feRE__IO;
    d = [0 0];
    a = 0;                                                 % the steady state of the toy model
    b = 0;
    s = o.sigma_0;                                         % variance of the mean over the one of the errors
    for j = 1:numel(rd)
        t = rd(j);
        g = s/(1 + s);
        a = o.rho*(a + g*(p(t) - a));
        if j > 1
            b = o.rho*(b + g*(p(t) - res.learning.pie.f_RE(t - 1) - b));
        else
            b = io(t);                                     % the RE forecast of the quarter before is not recorded
        end
        s = o.rho^2*(s - g*s) + o.sigma_v;
        d = max(d, abs([mn(t) - a, io(t) - b]));
    end
    moved = [max(abs(mn(rd))), max(abs(io(rd)))];
    c = toy_base(here);
    c.id = 'heur_means_presample';
    c.expectations.types = four_rules();
    c.expectations.types{4}.gain = struct('rule', 'constant', 'value', 0.02);
    c.switching = struct('intensity', 0.4/(1 - 0.7), 'memory', 0.7, 'inertia', 0.9);
    c.history = struct('mode', 'kalman');
    c.beliefs.init = struct('method', 'presample', 'date', qq(2004, 1));
    res = run(c);
    q = res.dates.init_date;
    K = res.kalman;
    m = zeros(1, 2);
    e = zeros(1, 2);
    lv = {'y', 'pie'};
    for i = 1:2
        x = lv{i};
        m(i) = mean(K.filtered.(x)(K.dates(1):q - 1));
        first = res.learning.([x '__LAA']).(['alpha_' x '__LAA'])(q);
        e(i) = abs((first - 0.02*K.filtered.(x)(q))/0.98 - m(i));
    end
    R = add(R, nm, all(d < 1e-12) && all(moved > 0.01) && all(e < 1e-10) && all(abs(m) > 1e-3), sprintf(['largest difference: rule ' ...
        '''mean'' %.2g, mean of the RE error %.2g (they move by %.2g and %.2g); start before learning %.2g (averages %.3f, %.3f)'], ...
        d, moved, max(e), m));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'heur H11: toy, adaptive rule and learned mean with a multiplier on their forecasts = formulas; aggregates and the IS curve';
try
    c = toy_base(here);
    c.id = 'heur_transform';
    c.expectations.types = {T('name', 'RE', 'kind', 're'), T('name', 'ADA', 'kind', 'rule', 'rule', '0.65*x{-1} + 0.35*self{-1}'), ...
        T('name', 'MN', 'kind', 'rule', 'rule', 'mean')};
    c.expectations.transforms = T('kind', 'multiplier', 'types', {{'ADA', 'MN'}}, 'value', 0.8, 'scope', 'learning');
    c.gain = struct('rule', 'constant', 'value', 0.05);
    c.switching = struct('intensity', 1, 'memory', 0.5);
    res = run(c);
    rd = res.dates.record;
    D = 0.8^2;                                             % the forecasts look two quarters ahead
    d = zeros(1, 4);
    for v = {'y', 'pie'}
        p = res.paths.(v{1});
        L = res.learning.(v{1});
        U = zeros(1, 3);
        a = 0;                                             % the steady state of the toy model
        ada = L.fb_ADA(rd(1));
        for j = 1:numel(rd)
            t = rd(j);
            if j > 1
                ada = 0.65*p(t - 1) + 0.35*ada;
                U = 0.5*U - 0.5*(p(t) - [L.f_RE(t - 1), D*before]).^2;
            end
            d(1) = max([d(1), abs(L.fb_ADA(t) - ada), abs(L.fb_MN(t) - a)]);
            d(2) = max([d(2), abs(L.f_ADA(t) - D*ada), abs(L.f_MN(t) - D*a), abs(L.f_RE(t) - L.fb_RE(t))]);
            n = exp(U - max(U))/sum(exp(U - max(U)));
            d(3) = max([d(3), abs([L.n_RE(t), L.n_ADA(t), L.n_MN(t)] - n)]);
            before = [ada, a];
            a = a + 0.05*(p(t) - a);
            d(4) = max(d(4), abs(res.learning.([v{1} '__MN']).(['alpha_' v{1} '__MN'])(t) - a));
        end
    end
    s = check_forecast(res, {'y', 'pie'});
    moved = max(abs(res.learning.pie.n_ADA(rd) - 1/3));
    R = add(R, nm, all([d s] < 1e-10) && moved > 0.01, sprintf(['largest difference: own forecasts %.2g, transformed ones %.2g, shares ' ...
        '%.2g, mean %.2g, aggregates %.2g, IS curve %.2g; largest move of a share %.2f'], d, s, moved));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'heur H13: toy economy with other means of its variables: forecasts and paths of every rule move by the means, shares stay';
try
    base = toy_base(here);
    [base.model, tidy] = with_means(here);
    means = T('y', 3, 'pie', -7, 'r', 5);
    base.gain = T('rule', 'constant', 'value', 0.03);
    base.projection.facility = 'plm_alm';
    RE = T('name', 'RE', 'kind', 're');
    LS = T('name', 'LS', 'kind', 'plm');
    KF = T('name', 'KF', 'kind', 'plm', 'plm', 'ar2', 'update', 'kf');
    MS = T('name', 'MS', 'kind', 'rule', 'rule', '0.5*mean + 0.5*self{-1}');
    TW = T('name', 'TW', 'kind', 'rule', 'rule', struct('expr', '0.2*mean + a*x{-1} + 0.3*self{-1} + 0.2*self{-2}', 'params', T('a', 0.3)));
    level = @(name, on, k) T('name', name, 'kind', 'level', 'base', on, 'k', k);
    all_types = {RE, LS, KF, MS, TW, T('name', 'SA', 'kind', 'plm', 'update', 'sac'), T('name', 'IO', 'kind', 're_mean'), ...
        T('name', 'ADA', 'kind', 'rule', 'rule', '0.65*x{-1} + 0.35*self{-1}'), ...
        T('name', 'MX', 'kind', 'rule', 'rule', '0.7*mean + 0.3*x{-1}'), level('L1', 'LS', 1), level('M2', 'MX', 2)};
    more = {T('expectations', T('types', {all_types}), 'switching', T('intensity', 0.25, 'inertia', 0.5))
        T('expectations', T('types', {all_types}, 're_info', 'lagged'), 'history', T('mode', 'kalman'), ...
        'switching', T('rule', 'bayes', 'bayes', T('forgetting', 0.95)))
        T('expectations', T('types', {{RE, KF, MS, TW, level('L2', 'KF', 2)}}), 'history', T('learn', false), 'switching', T('rule', 'bayes'))};
    d = zeros(3, 3);
    moved = zeros(1, 3);
    for i = 1:3
        c = base;
        c.id = sprintf('heur_means_%d', i);
        for g = fieldnames(more{i})'
            for h = fieldnames(more{i}.(g{1}))'
                c.(g{1}).(h{1}) = more{i}.(g{1}).(h{1});
            end
        end
        r1 = run(c);
        c.param_values = T('m_y', means.y, 'm_pie', means.pie, 'm_r', means.r);
        r2 = run(c);
        q = r1.dates.record;
        for x = {'y', 'pie', 'r'}
            d(i, 1) = max([d(i, 1); abs(r2.paths.(x{1})(q) - means.(x{1}) - r1.paths.(x{1})(q))]);
        end
        for x = {'y', 'pie'}
            A = r1.learning.(x{1});
            B = r2.learning.(x{1});
            for k = {r1.cfg.expectations.types.name}
                d(i, 2) = max([d(i, 2); abs(B.(['f_' k{1}])(q) - means.(x{1}) - A.(['f_' k{1}])(q))]);
                d(i, 3) = max([d(i, 3); abs(B.(['n_' k{1}])(q) - A.(['n_' k{1}])(q))]);
                moved(i) = max([moved(i); abs(A.(['n_' k{1}])(q) - A.(['n_' k{1}])(q(1)))]);
            end
        end
    end
    % the rule with two own past forecasts through a forecast without a history of learning (r2, means different from zero)
    e = 0;
    H = rule_history(c);
    hz = r2.dates.horizon;
    for x = {'y', 'pie'}
        w = zeros(1, 2);                                   % its past forecasts from the first quarter of the filter on
        a = means.(x{1});
        for t = H.(x{1}).Start + 5 : hz(1) - 2
            w = [0.2*a + 0.3*H.(x{1})(t - 1) + 0.3*w(1) + 0.2*w(2), w(1)];
        end
        for t = hz(1) - 1 : hz(end)
            al = r2.learning.([x{1} '__TW']).(['alpha_' x{1} '__TW'])(t - (t > hz(1) - 1));
            w = [0.2*al + 0.3*r2.paths.(x{1})(t - 1) + 0.3*w(1) + 0.2*w(2), w(1)];
            e = max(e, abs(w(1) - r2.learning.(x{1}).f_TW(t)));
        end
    end
    clear tidy
    R = add(R, nm, all(d(:) < 1e-8) && all(moved > 0.01) && e < 1e-8, sprintf(['largest difference (paths, forecasts, shares): ' ...
        'smoothed history %.2g, %.2g, %.2g; Kalman history %.2g, %.2g, %.2g; no history %.2g, %.2g, %.2g; ' ...
        'rule with two own forecasts %.2g; shares move by up to %.2f, %.2f and %.2f'], d', e, moved));
catch err
    R = add(R, nm, false, where(err));
end
end


function [d, tidy] = with_means(here)
% a copy of the toy model with one-step leads in which y, pie and r stand for deviations from the parameters m_y, m_pie and m_r
% (zero unless a scenario sets them); its observables stay deviations
d = tempname;
toyDir = fullfile(here, 'toy_nk');
copyfile(fullfile(toyDir, 'data'), fullfile(d, 'data'));
copyfile(fullfile(toyDir, 'model_spec.m'), d);
s = fileread(fullfile(toyDir, 'nk3_params.m'));
s = strrep(s, 'p = struct();', sprintf('p = struct(''m_y'', 0, ''m_pie'', 0, ''m_r'', 0);'));
put_text(fullfile(d, 'nk3_params.m'), s);
s = fileread(fullfile(toyDir, 'nk3_lead1.model'));
i = strfind(s, '!substitutions');
eqs = regexprep(s(i:end), '(?<![\w"])(y|pie|r)(\{[^}]*\})?(?!\w)', '($1$2 - m_$1)');
s = [strrep(s(1:i-1), 'rho_g, rho_u', 'rho_g, rho_u, m_y, m_pie, m_r'), eqs];
put_text(fullfile(d, 'nk3.model'), s);
tidy = onCleanup(@() rmdir(d, 's'));
end


function put_text(f, s)
h = fopen(f, 'w');
fwrite(h, s);
fclose(h);
end


% =========================================================================================
function R = bayes(R, here)
B = @hetlearn.switching.bayes;
nm = 'heur B1: weights with forgetting: one step (Raftery, Karny and Ettler 2010) and discounted sums over 60 quarters';
try
    % after the data of t - 1 the weights are (.8, .2): the call before this one has put them to the power .99
    n = B('weights', B_after([0.8 0.2], 0.99), log([0.1 0.3]), 1);
    d1 = max(abs(n - [0.568030 0.431970]));
    rs = RandStream('mt19937ar', 'Seed', 3);
    lp = 3*randn(rs, 60, 4);
    d2 = 0;
    for l = [1 0.95]
        w = log(ones(1, 4)/4);
        for t = 1:60
            [n, w] = B('weights', w, lp(t, :), l);
        end
        s = l.^(60:-1:1)*lp;                               % the forecast of the next quarter discounts once more
        z = exp(s - max(s));
        d2 = max([d2, abs(n - z/sum(z))]);
    end
    w = B_after([0.5 0.5 0], 1);
    [n, w] = B('weights', w, [0 -1 5], 0.9);
    [k, ~] = B('weights', w, [NaN 0 0], 0.9);
    ok = n(3) == 0 && w(3) == -Inf && all(isnan(k));
    R = add(R, nm, d1 < 1e-6 && d2 < 1e-13 && ok, sprintf(['one step %.2g, 60 quarters %.2g; a rule with share 0 keeps it, a missing ' ...
        'density gives NaN %d'], d1, d2, ok));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'heur B2: the density of the errors = a Student t written out, integrates to one; its variance follows the errors';
try
    S0 = [2 0.6; 0.6 1];
    m0 = 8;
    V = B('start', S0, 2, m0);
    rs = RandStream('mt19937ar', 'Seed', 4);
    E = cat(3, (chol(S0)'*randn(rs, 2, 40)), 3*(chol(S0)'*randn(rs, 2, 40)));
    d = 0;
    for l = [1 0.9]
        V = B('start', S0, 2, m0);
        A = repmat(m0*S0, 1, 1, 2);
        m = m0;
        for t = 1:40
            e = reshape(E(:, t, :), 2, 2);
            [lp, V] = B('density', V, e, l);
            for k = 1:2
                C = A(:, :, k)/m;
                w = gamma((m + 2)/2)/(gamma(m/2)*m*pi*sqrt(det(C)))*(1 + e(:, k)'/C*e(:, k)/m)^(-(m + 2)/2);
                d = max(d, abs(lp(k) - log(w)));
                A(:, :, k) = l*(A(:, :, k) + e(:, k)*e(:, k)');
            end
            m = l*(m + 1);
        end
    end
    v = V.S/V.m;
    one = integral(@(z) arrayfun(@(q) exp(B('density', B('start', 1.7, 1, 5), q, 1)), z), -Inf, Inf);
    [lp, W] = B('density', V, [1 NaN; 1 1], 1);
    keep = all(isnan(lp)) && isequal(W, V);
    bad = expect_id(@() B('start', [1 1; 1 1], 2, 5), 'hetlearn:switching:bayesStart') ...
        && expect_id(@() B('density', struct('S', ones(2, 2, 2), 'm', 5), ones(2, 2), 1), 'hetlearn:switching:bayesErrors');
    R = add(R, nm, d < 1e-10 && abs(one - 1) < 1e-8 && v(1, 1, 2) > 4*v(1, 1, 1) && keep && bad, sprintf(['largest difference %.2g; ' ...
        'integral - 1 = %.2g; variances %.2f and %.2f; missing data change nothing %d; singular matrices are errors %d'], ...
        d, one - 1, v(1, 1, 1), v(1, 1, 2), keep, bad));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'heur B3: which model wins: Table 1 of Evans, Honkapohja, Sargent and Williams (2013), 1,000 economies each';
try
    al = [0.1 0.5 0.7 0.85];
    want = [0 100; 5.7 82.7; 56.0 43.3; 70.0 30.0];        % drifting, constant
    [drift, const] = which_model_wins(al);
    d = max(abs([drift, const] - want), [], 2);
    R = add(R, nm, all(d < 5), sprintf(['drifting coefficients win in %.1f, %.1f, %.1f, %.1f percent (paper 0, 5.7, 56.0, 70.0), constant ones ' ...
        'in %.1f, %.1f, %.1f, %.1f (100, 82.7, 43.3, 30.0)'], drift, const));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'heur B4: toy, switching.rule = bayes, separate and common weights: shares = an independent calculation from the recorded forecasts';
try
    base = toy_base(here);
    base.gain = struct('rule', 'constant', 'value', 0.02);
    base.expectations.types = {struct('name', 'RE', 'kind', 're'), struct('name', 'BR', 'kind', 'plm'), ...
        struct('name', 'ADA', 'kind', 'rule', 'rule', '0.65*x{-1} + 0.35*self{-1}')};
    base.shares.init = struct('RE', 0.5, 'BR', 0.3, 'ADA', 0.2);
    base.switching = struct('rule', 'bayes', 'bayes', struct('forgetting', 0.95, 'prior_obs', 12));
    cases = {'per_variable', 'current', {'y', 'pie'}; 'universal', 'current', {'y', 'pie'}; 'per_variable', 'lagged', {'y'}};
    d = zeros(1, 3);
    s = zeros(3, 2);
    moved = zeros(1, 3);
    for i = 1:3
        c = base;
        c.id = sprintf('heur_bayes_%d', i);
        c.shares.structure = cases{i, 1};
        c.expectations.re_info = cases{i, 2};
        c.expectations.variables = cases{i, 3};
        G = num2cell(cases{i, 3});
        if strcmp(cases{i, 1}, 'universal')
            c.shares.master = cases{i, 3};
            G = cases(i, 3);
        end
        res = hetlearn.run(c, 'save', false, 'quiet', true);
        for g = 1:numel(G)
            [e, mv] = check_bayes(res, G{g}, 1 + strcmp(cases{i, 2}, 'lagged'));
            d(i) = max(d(i), e);
            moved(i) = max(moved(i), mv);
        end
        s(i, :) = check_forecast(res, cases{i, 3});
    end
    R = add(R, nm, all(d < 1e-9) && all(moved > 0.2) && all(s(:) < 1e-10), sprintf(['largest difference: separate %.2g, common %.2g, ' ...
        't-1 information %.2g; largest move of a share %.2f, %.2f, %.2f; aggregates %.2g'], d, moved, max(s(:))));
catch err
    R = add(R, nm, false, where(err));
end

nm = ['heur B5: toy, switching.rule = bayes in history.mode = kalman; log likelihood of hetlearn.estimate = the one of ' ...
    'hetlearn.run (< 1e-7)'];
try
    s = RandStream('mt19937ar', 'Seed', 8);
    c = struct('id', 'heur_bayes_estimation', 'model', fullfile(here, 'toy_nk'), 'model_params', '');
    c.expectations = struct('mode', 'switching', 'variables', {{'y', 'pie'}}, 'types', {base.expectations.types});
    c.shares.init = base.shares.init;
    c.gain = base.gain;
    c.switching = struct('rule', 'bayes');
    c.estimation.sample = [qq(2000, 1), qq(2029, 4)];
    c.estimation.presample = 4;
    c.estimation.params = {
        'kap',                        'gamma',     0.05, 0.02, [], [], []
        'std_e_u',                    'inv_gamma', 0.5,  2,    [], [], []
        'switching.bayes.forgetting', 'beta',      0.95, 0.03, 0,  1,  []
        'switching.bayes.prior_obs',  'gamma',     10,   4,    0,  [], []};
    E = hetlearn.estimation.problem(c);
    d = 0;
    for k = 1:3
        x = near_start(E, s, 0.6);
        [ll, out] = hetlearn.estimation.likelihood(E, x);
        assert(isempty(out.reason), out.reason);
        d = max(d, abs(ll - run_loglik(c, E, x)));
    end
    moves = true;
    for q = 3:4
        x1 = x;
        x1(q) = (x(q) + E.start(q))/2 + 0.02*(E.start(q) == x(q));
        moves = moves && abs(hetlearn.estimation.likelihood(E, x1) - ll) > 1e-6;
    end
    c = rmfield(c, 'estimation');
    c.history = struct('mode', 'kalman');
    c.forecast = struct('origin', qq(2020, 4), 'horizon', 4);
    res = hetlearn.run(c, 'save', false, 'quiet', true);
    [e, mv] = check_bayes(res, {'pie'}, 1);
    R = add(R, nm, d < 1e-7 && moves && e < 1e-9 && mv > 0.1, sprintf(['largest difference %.2g; log likelihood %.3f; forgetting and prior ' ...
        'observations matter %d; shares %.2g, largest move %.2f'], d, ll, moves, e, mv));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'heur B6: toy, switching.rule = bayes in density draws and in the shock decomposition = direct runs';
try
    c = base;
    c.id = 'heur_bayes_stages';
    [d, t] = stage_checks(c, {'density', 'decompose'});
    R = add(R, nm, all(d < 1e-10), ['largest difference: ' t]);
catch err
    R = add(R, nm, false, where(err));
end
end


function w = B_after(p, l)
% log weights in force after the weights p that include the last data
w = l*log(p);
end


function [drift, const] = which_model_wins(al)
% p_t = al*(forecast of p_t) + 0.5*z_{t-1} + e_t; two models of the coefficient on z, constant and random walk, each with its
% own Kalman filter; forecasts weighted with hetlearn.switching.bayes. 40,000 periods, 1,000 economies for each al
T = 40000;
N = 1000;
K = numel(al);
rs = RandStream('mt19937ar', 'Seed', 6);
a = repelem(al(:), N, 1);
n = N*K;
b = 0.5./(1 - a) + sqrt(0.2)*randn(rs, n, 2);
V = 0.2*ones(n, 2);
q = [0, 0.005^2];
w = log(0.5*ones(n, 2));
pr = 0.5*ones(n, 2);
z = randn(rs, n, 1);
for t = 1:T
    p = a.*sum(pr.*b, 2).*z + 0.5*z + randn(rs, n, 1);
    S = 1 + V.*z.^2;
    e = p - b.*z;
    [pr, w] = hetlearn.switching.bayes('weights', w, -0.5*log(2*pi*S) - e.^2./(2*S), 1);
    k = V.*z./S;
    b = b + k.*e;
    V = V - k.*V.*z + q;
    z = randn(rs, n, 1);
end
o = reshape(w(:, 2) - w(:, 1), N, K);
drift = 100*mean(o > log(1e8), 1)';
const = 100*mean(o < -log(1e8), 1)';
end


function [d, moved] = check_bayes(res, G, h)
% shares of the group G from the recorded forecasts; h: quarters between a forecast and the data it rests on
o = res.cfg;
names = {o.expectations.types.name};
b = o.switching.bayes;
rd = res.dates.record;
P = numel(G);
o2 = hetlearn.load_options(rmfield_if(o));
m = hetlearn.load_model(hetlearn.load_spec(o2.model), o2);
s = srf(m, 1:h);                                           % responses to one standard deviation of every shock
C = zeros(P);
for i = 1:P
    for j = 1:P
        C(i, j) = sum(sum(s.(G{i})(1:h, :).*s.(G{j})(1:h, :)));
    end
end
N = numel(names);
w = log(cellfun(@(k) o.shares.init.(k), names));
A = repmat(b.prior_obs*C, 1, 1, N);
m0 = b.prior_obs;
d = 0;
n = exp(w);
moved = 0;
for j = 1:numel(rd)
    t = rd(j);
    if j > 1
        for k = 1:N
            e = zeros(P, 1);
            for i = 1:P
                e(i) = res.paths.(G{i})(t) - res.learning.(G{i}).(['f_' names{k}])(t - 1);
            end
            S = A(:, :, k)/m0;
            w(k) = w(k) + gammaln((m0 + P)/2) - gammaln(m0/2) - 0.5*log(det(m0*pi*S)) - (m0 + P)/2*log(1 + e'*(S\e)/m0);
            A(:, :, k) = b.forgetting*(A(:, :, k) + e*e');
        end
        m0 = b.forgetting*(m0 + 1);
        w = b.forgetting*(w - max(w));
        n = exp(w)/sum(exp(w));
        w = log(n);
    end
    for k = 1:N
        x = res.learning.(G{1}).(['n_' names{k}])(t);
        d = max(d, abs(x - n(k)));
        moved = max(moved, abs(x - o.shares.init.(names{k})));
    end
end
end


function o = rmfield_if(o)
% the options of a run as a new configuration
if isfield(o, 'estimation')
    o = rmfield(o, 'estimation');
end
end


% =========================================================================================
function F = figure1()
% Anufriev and Hommes (2012), Figure 1: simulated prices, t = 0..50, groups 2, 1 and 7 (read from the vector graphics)
F = [49 50.5 51.52 53.10 53.95 53.97 53.58 53.10 53.14 53.43 54.12 55.02 55.75 56.31 57.16 57.91 58.24 57.51 56.12 55.39 55.88 ...
    55.76 55.81 56.24 56.43 56.86 56.94 57.48 57.21 56.23 56.06 55.44 56.00 56.70 57.50 57.95 57.73 57.24 57.15 56.40 55.60 ...
    56.34 56.79 56.84 57.65 57.81 57.85 57.03 56.85 57.60 57.96
    51 54 55.83 57.63 58.53 58.38 57.53 56.29 55.45 55.01 55.29 56.17 57.18 58.04 59.04 59.72 59.73 58.45 56.39 55.11 55.53 ...
    55.88 56.64 57.73 58.33 58.71 58.36 58.19 57.24 55.71 55.27 54.94 56.16 57.79 59.37 60.07 59.35 57.70 56.33 54.88 54.17 ...
    55.82 57.82 59.15 60.26 59.81 58.36 55.88 54.55 55.49 57.32
    44 48 52.57 57.99 63.06 67.01 69.36 69.84 68.82 66.39 63.08 59.26 55.27 52.10 50.91 51.73 54.35 57.56 60.58 63.45 65.79 ...
    65.32 62.71 59.13 55.47 53.68 54.10 57.17 60.47 62.31 62.90 61.07 59.07 57.40 57.05 57.86 58.96 59.83 60.53 59.82 58.31 ...
    58.20 58.44 58.77 59.96 60.47 60.43 59.16 58.35 58.81 59.37]';
end


function [D, t, W] = laboratory()
% Assenza, Heemeijer, Hommes and Massaro (2021): inflation and output gap of group 2 in treatment 4 and group 5 in treatment 3,
% periods 1..50, and the weights of ADA, WTR, STR, LAA in periods t (T4 pi, T4 y, T3 pi, T3 y), read from Figures 3 and 4
D = zeros(50, 2, 2);
D(:, 1, 1) = [4.914 4.945 4.633 3.511 2.178 1.680 1.338 1.484 2.213 2.804 2.936 2.618 2.047 1.949 1.911 2.124 2.522 2.798 2.690 ...
    2.113 1.667 1.738 2.377 2.531 2.246 1.964 2.141 2.244 1.997 1.832 1.988 2.106 2.054 2.039 1.980 2.017 1.982 1.907 1.920 1.984 ...
    2.028 1.930 2.064 2.160 2.015 1.987 2.033 2.109 2.050 1.975];
D(:, 2, 1) = [0.632 -0.323 -0.778 -0.977 -0.573 -0.266 0.274 0.737 0.937 0.704 0.044 -0.457 -0.561 -0.483 -0.056 0.050 0.257 0.031 ...
    -0.550 -0.373 0.212 0.634 0.544 -0.212 -0.483 -0.045 0.302 0.178 -0.312 -0.029 0.129 -0.145 0.019 -0.099 0.116 -0.005 -0.166 ...
    0.118 -0.049 0.150 -0.065 0.106 -0.027 -0.161 -0.019 0.059 0.025 0.013 -0.057 -0.178];
D(:, 1, 2) = [4.779 5.080 5.659 6.266 6.841 7.291 7.700 7.859 7.743 7.079 6.066 5.134 4.785 4.572 4.590 4.941 5.582 6.490 7.248 ...
    7.703 7.642 6.912 6.064 5.370 4.714 4.499 4.522 5.042 5.740 7.097 7.664 7.667 6.324 5.379 4.692 4.669 5.664 6.836 6.843 5.607 ...
    4.860 4.731 5.302 6.198 6.736 6.180 5.359 5.085 5.500 5.978];
D(:, 2, 2) = [1.540 1.271 0.680 0.273 -0.204 -0.539 -0.725 -0.837 -0.608 -0.283 0.272 0.767 1.132 1.260 1.187 0.908 0.260 -0.255 ...
    -0.489 -0.387 0.059 0.528 0.798 0.806 0.370 -0.089 -0.267 -0.027 0.440 1.426 1.434 0.878 0.120 -0.346 -0.277 0.295 0.910 0.874 ...
    0.295 -0.094 0.001 0.578 0.948 0.555 -0.065 -0.434 -0.141 0.333 0.288 0.012];
t = [3 4 5 8 15 25 50];
q = 0.25*ones(2, 4);
W = cat(3, [q; .325 .225 .225 .225; .318 .216 .292 .174; .236 .250 .206 .309; .085 .161 .072 .682; .837 .100 .010 .052], ...
    [q; .225 .225 .225 .325; .245 .165 .164 .426; .117 .079 .138 .666; .050 .032 .048 .870; .899 .019 .003 .078], ...
    [q; .225 .229 .308 .238; .164 .167 .495 .173; .079 .081 .591 .250; .027 .096 .280 .597; .172 .008 .038 .783], ...
    [q; .297 .226 .249 .228; .216 .165 .453 .166; .104 .080 .518 .298; .036 .028 .184 .752; .240 .101 .015 .644]);
end


% =========================================================================================
function ok = expect_id(f, id)
ok = false;
try
    f();
catch err
    ok = strcmp(err.identifier, id);
end
end


function s = where(err)
s = err.message;
if ~isempty(err.stack)
    s = sprintf('%s (%s, line %d)', s, err.stack(1).name, err.stack(1).line);
end
end


function R = add(R, name, pass, msg)
R(end+1) = struct('name', name, 'pass', logical(pass), 'msg', msg);
end
