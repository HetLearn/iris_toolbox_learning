function R = test_level_types(part)
%TEST_LEVEL_TYPES  Level-k agents: types of kind 'level' (docs/USER_GUIDE.md section 7.1).
%
%   R = test_level_types()        every part
%   R = test_level_types(part)    'formulas' | 'toy' | 'runs' | 'uses' | 'estimate' | 'options' (or a cellstr of them)
%
%   Small models with known answers (no data)
%   K1   asset market with announced dividends, level 0 forecasts a constant: the forecast of level k is the sum of the first k
%        terms of the present value plus the discounted constant, for a positive and a negative feedback and for both
%        information sets; announcements for more than k quarters ahead have no effect
%   K2   levels on rational expectations are rational expectations
%   K3   Evans, Gibbs and McGough (2025, AEJ: Macroeconomics 17(2)), Theorem 3: with fixed shares and a learned mean as level 0
%        the belief returns to the steady state at the rate 1 - g*(1 - psi)
%   K4   the New Keynesian application of the paper: forecasts of inflation of levels 1 to 100 on the curves of its Figure 3;
%        output and inflation if everybody is of level k; fixed prices in closed form (eq. 10)
%   Toy New Keynesian model (tests/toy_nk)
%   K5   the coefficients of levels 1 to 3 at random beliefs = a solution written out here without IRIS: AR(1), AR(2) and VAR(1)
%        learners, a rule with two lags, both information sets, one and two learning variables, model-consistent RE agents
%        beside them; two groups of levels, each on a level 0 of its own, and two types of the same level
%   K6   if everybody is of level k and no shocks arrive, the outcome is the forecast of level k + 1 (also with auxiliary
%        regressors in the PLM of level 0)
%   K7   a run with switching: every recorded forecast of the levels = the solution written out here at the recorded beliefs;
%        aggregate expectations and the IS curve in the forecast; the same with history.mode = 'kalman' and with
%        beliefs that start from a training sample; with two groups of levels, the first on beliefs that never change; and in
%        the quarters after the projection facility has taken beliefs back
%   K8   decomposition, density forecasts
%   K9   beliefs.init.method = 'equilibrium': the beliefs are the moments of the economy in which these agents live
%   K10  the log likelihood of hetlearn.estimate = the one of hetlearn.run
%   K11  a level economy without a stable solution: the beliefs go back, with the state of a Kalman filter; the run stops
%        where nothing may go back
%   K12  options that are errors
%   K13  beliefs from the quarters before learning, where the beliefs of the RE model would leave a level economy without a
%        solution: the run does not need these economies

if nargin < 1 || isempty(part)
    part = {'formulas', 'toy', 'runs', 'uses', 'estimate', 'options'};
end
part = cellstr(part);
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, 'scenarios'));
R = struct('name', {}, 'pass', {}, 'msg', {});
if any(strcmp(part, 'formulas'))
    R = formulas(R, here);
end
if any(strcmp(part, 'toy'))
    R = toy(R, here);
end
if any(strcmp(part, 'runs'))
    R = runs(R, here);
end
if any(strcmp(part, 'uses'))
    R = uses(R, here);
end
if any(strcmp(part, 'estimate'))
    R = estimate(R, here);
end
if any(strcmp(part, 'options'))
    R = options(R, here);
end
end


% =========================================================================================
function R = formulas(R, here)
nm = 'level K1: asset market with announced dividends: level k = k terms of the present value; later news has no effect';
try
    d = zeros(2, 2);
    news = true;
    a = 40;
    rho = 0.5;
    ks = [1 2 3 4 6];
    fb = [1/1.05, -0.8];                                   % feedback 1/(1 + rint)
    info = {'current', 'lagged'};
    for i = 1:2
        for j = 1:2
            c = market_base(here, 1/fb(i) - 1);
            c.expectations.types = [{T('name', 'M', 'kind', 'rule', 'rule', 'mean', 'update', 'fixed')}, levels_on('M', ks)];
            c.expectations.re_info = info{j};
            c.beliefs.init = T('method', 'user', 'values', T('p__M', T('alpha', a)));
            [ctx, S] = agents(c);
            st = ctx.nt.levels.states;
            for k = ks
                v = S.levels.(sprintf('L%d', k)).p;
                w = zeros(size(v));
                w(1) = fb(i)^k*a + sum(fb(i).^(1:k))*3;
                for q = 1:k                                % the dividend q quarters after t, with information up to t or t - 1
                    h = q + j - 1;
                    w(1 + find(strcmp(st, 'd'))) = w(1 + find(strcmp(st, 'd'))) + fb(i)^q*rho^h;
                    for s = 1:min(h, 4)                    % announced 4 - s quarters before the date of the information
                        z = 1 + find(strcmp(st, lagname('n', 4 - s)));
                        w(z) = w(z) + fb(i)^q*rho^(h - s);
                    end
                end
                d(i, j) = max([d(i, j); abs(v - w)]);
                now = abs(v(1 + find(strcmp(st, 'n'))));   % the announcement of the last known quarter
                news = news && (now < 1e-13 && k + j - 1 < 4 || now > 1e-3 && k + j - 1 >= 4);
            end
        end
    end
    R = add(R, nm, max(d(:)) < 1e-11 && news, sprintf(['largest difference: feedback 0.95 %.2g (information t-1: %.2g), feedback -0.8 ' ...
        '%.2g (%.2g); announcements more than k quarters ahead are ignored %d'], d(1, :), d(2, :), news));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'level K2: levels on rational expectations = rational expectations, both information sets and variants';
try
    d = 0;
    n = 0;
    for info = {'current', 'lagged'}
        for variant = {'anchored', 'model_consistent'}
            for pk = {'asset_market', 'nk3eq'}
                c = market_base(here, 0.05);
                if strcmp(pk{1}, 'nk3eq')
                    c.model = fullfile(here, 'models', 'nk3eq');
                    c.expectations.variables = {'y', 'pi'};
                    c.param_values = T('rho', 0.7);
                end
                c.expectations.types = [{T('name', 'RE', 'kind', 're')}, levels_on('RE', [1 3])];
                c.expectations.re_info = info{1};
                c.expectations.re_variant = variant{1};
                [ctx, S] = agents(c);
                c.expectations.re_variant = 'anchored';
                c.expectations.types = c.expectations.types(1);
                o = hetlearn.load_options(c);
                [m, mi] = hetlearn.load_model(hetlearn.load_spec(o.model), o);
                for x = ctx.learnVars
                    pn = hetlearn.plm.anchor_names(x{1}, ctx.nt.levels.states);
                    want = cellfun(@(p) m.(p), pn(:));
                    for k = {'L1', 'L3'}
                        d = max([d; abs(S.levels.(k{1}).(x{1}) - want)]);
                        n = n + 1;
                    end
                    assert(max(abs(want)) > 0.1 && isequal(sort(ctx.nt.levels.states), sort(mi.meta.re_states)));
                end
            end
        end
    end
    R = add(R, nm, d < 1e-10, sprintf('largest difference %.2g in %d forecasts', d, n));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'level K3: fixed shares and a learned mean as level 0: the belief follows Theorem 3 of Evans, Gibbs and McGough (2025)';
try
    g = 0.2;
    n = [0.4 0.3 0 0.2 0.1];                               % levels 0..4
    fb = [1/1.05, -0.8];
    d = [0 0];
    r = [0 0];
    for i = 1:2
        c = market_base(here, 1/fb(i) - 1);
        c.expectations.mode = 'fixed_shares';
        c.expectations.types = [{T('name', 'M', 'kind', 'rule', 'rule', 'mean', 'gain', T('rule', 'constant', 'value', g))}, ...
            levels_on('M', 1:4)];
        c.shares.fixed = T('M', n(1), 'L1', n(2), 'L2', n(3), 'L3', n(4), 'L4', n(5));
        steady = 3*fb(i)/(1 - fb(i));
        c.beliefs.init = T('method', 'user', 'values', T('p__M', T('alpha', steady + 10)));
        [ctx, S] = agents(c);
        psi = fb(i)*sum(fb(i).^(0:4).*n);
        r(i) = 1 - g*(1 - psi);
        x = T('p', NaN(30, 1), 'd', zeros(30, 1), 'n', zeros(30, 1), 'p_exp1_RE', zeros(30, 1));
        x.p(1:4) = steady;
        for t = 5:30
            getVal = @(name, j) x.(name)(t + j);
            [F, X] = hetlearn.engine.ntypes('forecasts', ctx, S, getVal, 'history', t);
            f = cellfun(@(k) F.p.(k), {'M', 'L1', 'L2', 'L3', 'L4'});
            d(i) = max([d(i), abs(f - steady - fb(i).^(0:4)*(S.phi.p__M - steady))]);
            x.p(t) = fb(i)*(f*n' + 3);
            getVal = @(name, j) x.(name)(t + j);
            S = hetlearn.engine.update_learning(ctx, S, t, getVal, F, X, t == 5, []);
            d(i) = max(d(i), abs(S.phi.p__M - steady - r(i)^(t - 4)*10));
        end
    end
    R = add(R, nm, all(d < 1e-10), sprintf('largest difference %.2g and %.2g; the distance shrinks by the factor %.3f and %.3f per quarter', d, r));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'level K4: stagnation and forward guidance: Figure 3 of Evans, Gibbs and McGough (2025) and everybody of level k';
try
    ks = [1 2 3 10 28 100];
    nu = [0.17564 0.18064 0.17064 1];
    want = [-0.0327 -0.0861 -0.1518 -0.6257 -0.9972 -0.4426        % E pi in S, percent at an annual rate (curves of the figure)
        -0.0327 -0.0863 -0.1521 -0.6373 NaN -1.0967
        -0.0327 -0.0860 -0.1514 -0.6138 NaN 0.2856];
    out = [-0.5000 -0.0400 0.5000 0.0400; -0.9129 -0.1054 0.9163 0.1059; -1.2568 -0.1858 1.2663 0.1878    % x, pi in S; x, pi in F
        -1.5457 -0.2739 1.5632 0.2783; -2.6795 -0.8338 2.7839 0.8845];
    none = [-0.5000 -0.0400; -0.9545 -0.1120; -1.3716 -0.2095; -1.7581 -0.3273; -3.9458 -1.4485];         % without guidance
    d = zeros(1, 4);
    for i = 1:4
        [f, y] = guidance(here, ks, T('nu', nu(i)));
        if i < 4
            d(1) = max([d(1), abs(f(2, :) - want(i, :))]);
        end
        if i == 1
            d(2) = max(abs(y(:, 1:5)' - out), [], 'all');
        elseif i == 4
            d(3) = max(abs(y(1:2, 1:5)' - none), [], 'all');
        end
    end
    [~, y] = guidance(here, ks, T('nu', 1, 'kap', 0));
    d(4) = max(abs(y(1, :) + 0.5*(1 - 0.9.^([0 ks] + 1))/0.1));
    R = add(R, nm, d(1) < 2.5e-4 && all(d(2:3) < 6e-5) && d(4) < 1e-10, sprintf(['largest distance to the three curves %.2g; everybody of ' ...
        'level k: %.2g with and %.2g without guidance; fixed prices %.2g'], d));
catch err
    R = add(R, nm, false, where(err));
end
end


function [f, y] = guidance(here, ks, values)
% forecasts [x; pi] of the levels ks in state S (percent; pi annual) and outcomes [x_S; pi_S; x_F; pi_F] if everybody is of
% level 0, ks(1), ...
c = T('id', 'level_guidance', 'model', fullfile(here, 'models', 'guidance'), 'model_params', '');
c.expectations = T('mode', 'switching', 'variables', {{'x', 'pi'}}, 'types', {[{T('name', 'Z', 'kind', 'rule', 'rule', '0')}, ...
    levels_on('Z', ks)]});
c.projection.facility = 'none';
[ctx, S] = agents(c);
ctx.fast = [];
values.fpi = 0;                                            % the rate stays at zero in S and F
ctx.nt.level_model = assign(ctx.nt.level_model, values);
[lev, why] = hetlearn.engine.levels('at', ctx, S.phi);
assert(isempty(why), why);
p = get(ctx.nt.level_model, 'parameters');
st = ctx.nt.levels.states;
f = NaN(2, numel(ks));
y = NaN(4, 1 + numel(ks));
for k = 0:numel(ks)
    E = zeros(2);                                          % columns S, F
    if k > 0
        L = lev.(sprintf('L%d', ks(k)));
        E = [L.x(1 + [find(strcmp(st, 'dS')), find(strcmp(st, 'dF'))])'; L.pi(1 + [find(strcmp(st, 'dS')), find(strcmp(st, 'dF'))])'];
        f(:, k) = 100*E(:, 1).*[1; 4];
    end
    B = [1, p.sig; p.kap, p.xi + p.kap*p.sig];
    Y = p.sig*[1; p.kap]*[p.rS, p.rN] + B*E;
    y(:, k + 1) = 100*Y(:).*[1; 4; 1; 4];
end
end


function c = market_base(here, rint)
c = T('id', 'level_market', 'model', fullfile(here, 'models', 'asset_market'), 'model_params', '', 'param_values', T('rint', rint));
c.expectations = T('mode', 'switching', 'variables', {{'p'}});
c.projection.facility = 'none';
end


function L = levels_on(base, ks)
L = arrayfun(@(k) T('name', sprintf('L%d', k), 'kind', 'level', 'base', base, 'k', k), ks, 'UniformOutput', false);
end


function s = T(varargin)
s = struct(varargin{:});
end


function s = lagname(v, l)
s = v;
if l > 0
    s = sprintf('%s{-%d}', v, l);
end
end


function [ctx, S] = agents(c)
% the agents of a scenario in their initial state, without data
o = hetlearn.load_options(c);
spec = hetlearn.load_spec(o.model);
[m, info] = hetlearn.load_model(spec, o);
ctx = struct('opts', o, 'spec', spec, 'info', info, 'sys', info.sys, 'learnVars', {info.learnVars});
[S, ctx] = hetlearn.engine.state_init(ctx, m, []);
end


% =========================================================================================
function R = toy(R, here)
nm = 'level K5: toy, levels 1 to 3 at random beliefs = a solution written out here';
try
    cases = {                                              % name, variables, info of level 0, re_info, type of level 0
        'AR(1)',            {'y', 'pie'}, 'lagged',  'current', T('kind', 'plm')
        'AR(1), t',         {'y', 'pie'}, 'current', 'current', T('kind', 'plm')
        'AR(2)',            {'y', 'pie'}, 'lagged',  'current', T('kind', 'plm', 'plm', 'ar2')
        'VAR(1)',           {'y', 'pie'}, 'lagged',  'current', T('kind', 'plm', 'plm', 'var1')
        'rule',             {'y', 'pie'}, 'lagged',  'current', T('kind', 'rule', 'rule', '0.5*x{-1} + 0.2*x{-3} - 0.1*r{-2}')
        'mean',             {'y', 'pie'}, 'lagged',  'current', T('kind', 'rule', 'rule', '0.4*mean + 0.3*x{-1}')
        'AR(1), y',         {'y'},        'lagged',  'current', T('kind', 'plm')
        'AR(1), y, t-1',    {'y'},        'lagged',  'lagged',  T('kind', 'plm')
        'AR(2), y, t-1',    {'y'},        'lagged',  'lagged',  T('kind', 'plm', 'plm', 'ar2')
        'rule, y, t-1',     {'y'},        'lagged',  'lagged',  T('kind', 'rule', 'rule', '0.5*x{-1} + 0.2*x{-3} - 0.1*r{-2}')
        'AR(1), y, t-1, RE', {'y'},       'lagged',  'lagged',  T('kind', 'plm')
        'mean, y, t-1, RE', {'y'},        'lagged',  'lagged',  T('kind', 'rule', 'rule', '0.4*mean + 0.3*x{-1}')};
    rs = RandStream('mt19937ar', 'Seed', 8);
    d = zeros(1, size(cases, 1));
    big = 0;
    for i = 1:size(cases, 1)
        c = toy_base(here);
        c.id = sprintf('level_coef_%d', i);
        c.expectations.variables = cases{i, 2};
        c.expectations.re_info = cases{i, 4};
        c.beliefs.info = cases{i, 3};
        b = cases{i, 5};
        b.name = 'LS';
        c.expectations.types = [{b}, levels_on('LS', 1:3)];
        consistent = endsWith(cases{i, 1}, 'RE');          % agents with model-consistent RE beside them
        if consistent
            c.expectations.types = [{T('name', 'RE', 'kind', 're')}, c.expectations.types];
            c.expectations.re_variant = 'model_consistent';
        end
        [ctx, S] = agents(c);
        assert(any([ctx.nt.levels.own] > 0) == consistent, 'the forecast of these RE agents is not a state');
        for j = 1:3
            S.phi = random_beliefs(S.phi, rs);
            for solver = {'iris', 'fast'}
                ctx.fast = [];
                if strcmp(solver{1}, 'fast')
                    ctx.fast = fast_model(ctx, S);
                end
                [lev, why] = hetlearn.engine.levels('at', ctx, S.phi);
                assert(isempty(why), why);
                for k = 1:3
                    w = by_hand(ctx, S.phi, 'LS', k);
                    for x = ctx.learnVars
                        v = lev.(sprintf('L%d', k)).(x{1});
                        d(i) = max([d(i); abs(v - w.(x{1}))]);
                        big = max([big; abs(v)]);
                    end
                end
            end
        end
    end
    R = add(R, nm, max(d) < 1e-9*max(1, big), [sprintf('largest coefficient %.1f; largest difference: ', big), ...
        strjoin(arrayfun(@(i) sprintf('%s %.2g', cases{i, 1}, d(i)), 1:numel(d), 'UniformOutput', false), ', ')]);
catch err
    R = add(R, nm, false, where(err));
end

nm = 'level K5: toy, two groups of levels: each = the solution written out for its own level 0; two types of one level are alike';
try
    c = toy_base(here);
    c.id = 'level_two_groups';
    c.expectations.types = {T('name', 'LS', 'kind', 'plm'), T('name', 'RU', 'kind', 'rule', 'rule', '0.4*mean + 0.3*x{-1}'), ...
        T('name', 'A1', 'kind', 'level', 'base', 'LS', 'k', 1), T('name', 'B2', 'kind', 'level', 'base', 'RU', 'k', 2), ...
        T('name', 'A2', 'kind', 'level', 'base', 'LS', 'k', 2), T('name', 'B1', 'kind', 'level', 'base', 'RU', 'k', 1), ...
        T('name', 'B1b', 'kind', 'level', 'base', 'RU', 'k', 1)};
    of = {'A1', 'LS', 1; 'A2', 'LS', 2; 'B1', 'RU', 1; 'B2', 'RU', 2; 'B1b', 'RU', 1};
    [ctx, S] = agents(c);
    rs = RandStream('mt19937ar', 'Seed', 9);
    d = 0;
    apart = Inf;
    for j = 1:3
        S.phi = random_beliefs(S.phi, rs);
        for solver = {'iris', 'fast'}
            ctx.fast = [];
            if strcmp(solver{1}, 'fast')
                ctx.fast = fast_model(ctx, S);
            end
            [lev, why] = hetlearn.engine.levels('at', ctx, S.phi);
            assert(isempty(why), why);
            for i = 1:size(of, 1)
                w = by_hand(ctx, S.phi, of{i, 2}, of{i, 3});
                for x = ctx.learnVars
                    d = max([d; abs(lev.(of{i, 1}).(x{1}) - w.(x{1}))]);
                end
            end
            apart = min(apart, abs(lev.A1.pie(1) - lev.B1.pie(1)));
        end
    end
    R = add(R, nm, numel(ctx.nt.levels) == 2 && d < 1e-9 && apart > 1e-3, sprintf(['%d groups, largest difference %.2g; the constants ' ...
        'of level 1 are at least %.2g apart'], numel(ctx.nt.levels), d, apart));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'level K6: toy, everybody of level k, no shocks in the forecast: the outcome of the next quarter = the forecast of level k + 1';
try
    v = {'y', 'pie'};
    P = T('kind', 'plm', 'update', 'fixed');
    start = T('y__B', T('alpha', 0.1, 'beta', 0.6), 'pie__B', T('alpha', 0.05, 'beta', 0.4));
    M = T('kind', 're_mean', 'update', 'fixed');
    mean0 = T('y_feRE__B', T('alpha', 0.4), 'pie_feRE__B', T('alpha', -0.2));
    cases = {'PLM',           v,     'lagged',  'current', P, start
        'PLM, t',             v,     'current', 'current', P, start
        'RE plus mean',       v,     'lagged',  'current', M, mean0
        'rule',               v,     'lagged',  'current', T('kind', 'rule', 'rule', '0.5*x{-1} + 0.3*x{-2}'), []
        'PLM, y, t-1',        {'y'}, 'lagged',  'lagged',  P, rmfield(start, 'pie__B')
        'RE plus mean, y, t-1', {'y'}, 'lagged', 'lagged', M, rmfield(mean0, 'pie_feRE__B')
        'RE plus mean, y, t-1, RE', {'y'}, 'lagged', 'lagged', M, rmfield(mean0, 'pie_feRE__B')
        'PLM with other variables', v, 'lagged', 'current', T('kind', 'plm', 'update', 'fixed', 'plm', T('by_var', ...
            T('y', T('regressors', {{'y{-1}', 'r{-1}'}}, 'constant', true), 'pie', T('regressors', {{'pie{-1}', 'y{-2}'}}, 'constant', true)))), ...
            T('y__B', T('alpha', 0.1, 'beta', [0.6; -0.2]), 'pie__B', T('alpha', 0.05, 'beta', [0.4; 0.1]))};
    d = zeros(1, size(cases, 1));
    path = Inf;
    for i = 1:size(cases, 1)
        c = toy_base(here);
        c.id = sprintf('level_all_%d', i);
        c.shocks = T('source', 'none');
        c.projection.facility = 'none';
        c.expectations.mode = 'fixed_shares';
        c.expectations.variables = cases{i, 2};
        c.expectations.re_info = cases{i, 4};
        c.beliefs.info = cases{i, 3};
        b = cases{i, 5};
        b.name = 'B';
        c.expectations.types = [{b}, levels_on('B', 1:3)];
        if endsWith(cases{i, 1}, 'RE')
            c.expectations.re_variant = 'model_consistent';
        end
        if ~isempty(cases{i, 6})
            c.beliefs.init = T('method', 'user', 'values', cases{i, 6});
        end
        all_of = {'B', 'L1', 'L2', 'L3'};
        for k = 1:3
            c.shares.fixed = cell2struct(num2cell(double(1:4 == k))', all_of, 1);
            res = hetlearn.run(c, 'save', false, 'quiet', true);
            hz = res.dates.horizon;
            if endsWith(cases{i, 1}, 'RE')                 % the RE forecast used in the first quarter was made in the history
                hz = hz(2:end);
            end
            for x = cases{i, 2}
                got = res.paths.(x{1})(hz(2:end));
                f = res.learning.(x{1}).(['f_' all_of{k + 1}])(hz(1:end-1));
                d(i) = max([d(i); abs(got - f)]);
                path = min(path, max(abs(got)));
            end
        end
    end
    R = add(R, nm, max(d) < 1e-9 && path > 1e-2, ['largest difference: ', strjoin(arrayfun(@(i) sprintf('%s %.2g', cases{i, 1}, d(i)), ...
        1:numel(d), 'UniformOutput', false), ', '), sprintf('; smallest path %.2g', path)]);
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
c = T('model', toyDir, 'model_params', '');
c.forecast = T('origin', qq(2020, 4), 'horizon', 12);
c.expectations = T('mode', 'switching', 'variables', {{'y', 'pie'}});
hz = qq(2021, 1):qq(2023, 4);
rs = RandStream('mt19937ar', 'Seed', 21);
c.shocks.add = {{'e_g', hz, 0.4*randn(rs, 12, 1)}, {'e_u', hz, 0.2*randn(rs, 12, 1)}};
end


function phi = random_beliefs(phi, rs)
% constants up to 0.3, coefficients that keep the PLM stationary
for k = fieldnames(phi)'
    p = phi.(k{1});
    p(1) = 0.6*rand(rs) - 0.3;
    n = numel(p) - 1;
    p(2:end) = (0.9*rand(rs, n, 1) - 0.1)/max(1, n);
    phi.(k{1}) = p;
end
end


function f = fast_model(ctx, S)
% the solver of hetlearn.estimate for the economies of the levels
n1 = T();
for x = ctx.learnVars
    n1.(x{1}) = double(ctx.nt.byvar.(x{1}).types == 1);
end
P = hetlearn.engine.facility('params', ctx.sys, S.phi, ctx.learnVars, n1, S.levels);
f = hetlearn.engine.fast_solver('setup', ctx.nt.level_model, fieldnames(P));
[f, ok] = hetlearn.engine.fast_solver('values', f, ctx.nt.level_model);
assert(ok);
end


function w = by_hand(ctx, phi, base, k)
% The toy model written out. w.<x> = [constant; coefficients on the states of the levels on base] of the forecast of x_{t+1}
% by level k.
% z = [y pie r g u], Z = [z; z{-1}; z{-2}]. Every economy: A0*z = A1*z{-1} + B1*[E y{+1}; E pie{+1}] + B2*E pie{+2}, solved by
% repeated substitution for z_t = M*Z_{t-1} + m; learning variables: forecasts a + C*Z_t + D*Z_{t-1}, the others: RE.
back = cd(ctx.spec.folder);
q = nk3_params();
cd(back);
if isstruct(ctx.opts.param_values)
    for p = fieldnames(ctx.opts.param_values)'
        q.(p{1}) = ctx.opts.param_values.(p{1});
    end
end
V = {'y', 'pie', 'r', 'g', 'u'};
b = q.bet/(1 + q.bet*q.iota);
s = (1 - q.h)/(q.sig*(1 + q.h));
A0 = [1 0 s -1 0; -q.kap 1 0 0 -1; -(1 - q.rho_r)*q.phi_y - q.phi_dy, -(1 - q.rho_r)*q.phi_pi, 1, 0, 0; 0 0 0 1 0; 0 0 0 0 1];
A1 = [q.h/(1 + q.h) 0 0 0 0; 0 q.iota/(1 + q.bet*q.iota) 0 0 0; -q.phi_dy 0 q.rho_r 0 0; 0 0 0 q.rho_g 0; 0 0 0 0 q.rho_u];
B1 = [1/(1 + q.h) s; 0 b - q.c2; 0 0; 0 0; 0 0];
B2 = [0; q.c2; 0; 0; 0];
group = ctx.nt.levels(strcmp({ctx.nt.types([ctx.nt.levels.base]).name}, base));
two = group.lag == 1;                                     % information up to t - 1
F = level0(ctx, phi, base, V);
for j = 1:k
    [M, m] = economy(F, A0, A1, B1, B2, ctx.learnVars);
    G = [M; eye(10, 15)];                                  % Z_t = G*Z_{t-1} + g
    g = [m; zeros(10, 1)];
    for x = ctx.learnVars
        e = double(strcmp(V, x{1}));
        e = [e, zeros(1, 10)]; %#ok<AGROW>
        if two                                             % E_{t-1} x_{t+1}
            F.(x{1}) = T('a', e*(G*g + g), 'C', zeros(1, 15), 'D', e*G*G);
        else
            F.(x{1}) = T('a', e*g, 'C', e*G, 'D', zeros(1, 15));
        end
    end
end
st = group.states;
w = T();
for x = ctx.learnVars
    f = F.(x{1});
    v = f.C;
    if two
        v = f.D;
    end
    w.(x{1}) = [f.a; zeros(numel(st), 1)];
    for i = 1:15
        z = find(strcmp(st, lagname(V{mod(i - 1, 5) + 1}, floor((i - 1)/5))));
        if isempty(z)
            assert(abs(v(i)) < 1e-12, 'a state is missing in the list');
        else
            w.(x{1})(1 + z) = v(i);
        end
    end
end
end


function F = level0(ctx, phi, base, V)
% forecast of level 0 for every learning variable: a + C*Z_t + D*Z_{t-1}
t = ctx.info.nt.types(strcmp({ctx.info.nt.types.name}, base));
lv = ctx.learnVars;
at = @(v, l) double((1:15) == 5*l + find(strcmp(V, v)));    % v{-l} in Z_t; in Z_{t-1}: v{-l-1}
F = T();
own = @(x) phi.([x '__' base]);
for x = lv
    x1 = x{1};
    f = T('a', 0, 'C', zeros(1, 15), 'D', zeros(1, 15));
    if strcmp(t.kind, 'rule')
        if ~isempty(t.sys)                                 % the rule with the learned mean
            f.a = 0.4*own(x1);
            f.D = 0.3*at(x1, 0);
        else
            f.D = 0.5*at(x1, 0) + 0.2*at(x1, 2) - 0.1*at('r', 1);
        end
    else
        p = own(x1);
        n = numel(p) - 1;
        if n == 1 && strcmp(t.info, 'current')
            f.a = p(1);
            f.C = p(2)*at(x1, 0);
        elseif n == 1                                      % AR(1), two quarters ahead from t - 1
            f.a = p(1)*(1 + p(2));
            f.D = p(2)^2*at(x1, 0);
        elseif numel(unique(t.sys.eq(1).reg_names)) > 1    % VAR(1)
            r = [own('y')'; own('pie')'];                  % [constant, y, pie] by row
            B = r(:, 2:3);
            i = find(strcmp({'y', 'pie'}, x1));
            a = r(:, 1) + B*r(:, 1);
            BB = B*B;
            f.a = a(i);
            f.D = BB(i, 1)*at('y', 0) + BB(i, 2)*at('pie', 0);
        else                                               % AR(2)
            f.a = p(1)*(1 + p(2));
            f.D = (p(2)^2 + p(3))*at(x1, 0) + p(2)*p(3)*at(x1, 1);
        end
    end
    F.(x1) = f;
end
end


function [M, m] = economy(F, A0, A1, B1, B2, lv)
M = zeros(5, 15);
m = zeros(5, 1);
names = {'y', 'pie'};
for it = 1:20000
    G = [M; eye(10, 15)];
    g = [m; zeros(10, 1)];
    a1 = zeros(2, 1);
    P1 = zeros(2, 15);
    Q1 = zeros(2, 15);
    for i = 1:2
        e = double((1:15) == i);
        if any(strcmp(lv, names{i}))
            f = F.(names{i});
            a1(i) = f.a;
            P1(i, :) = f.C;
            Q1(i, :) = f.D;
        else
            a1(i) = e*g;
            P1(i, :) = e*G;
        end
    end
    if any(strcmp(lv, 'pie'))                              % the forecast that will be made in t + 1
        f = F.pie;
        a2 = f.a + f.C*g;
        P2 = f.C*G + f.D;
    else
        e = double((1:15) == 2);
        a2 = e*(G*g + g);
        P2 = e*G*G;
    end
    lag = @(P) [P(:, 6:15), zeros(size(P, 1), 5)];         % what Z_t takes from Z_{t-1}
    L = A0 - B1*P1(:, 1:5) - B2*P2(:, 1:5);
    M1 = L \ ([A1, zeros(5, 10)] + B1*(lag(P1) + Q1) + B2*lag(P2));
    m1 = L \ (B1*a1 + B2*a2);
    done = max(abs([M1(:) - M(:); m1 - m])) < 1e-13*max(1, max(abs(M1(:))));
    M = M1;
    m = m1;
    if done
        return
    end
end
error('test:economy', 'the solution by substitution does not converge');
end


% =========================================================================================
function R = runs(R, here)
nm = 'level K7: toy, RE, AR(1) learners and levels 1 to 3 with switching: forecasts of the levels = the solution written out here';
R = add_run(R, nm, here, T());
nm = 'level K7: the same with history.mode = kalman';
R = add_run(R, nm, here, T('history', T('mode', 'kalman')));
nm = 'level K7: the same with beliefs that start from a presample, y only, information up to t-1, model-consistent RE';
c = T('beliefs', T('init', T('method', 'presample')), 'history', T('mode', 'kalman'));
c.expectations = T('variables', {{'y'}}, 're_info', 'lagged', 're_variant', 'model_consistent');
R = add_run(R, nm, here, c);

nm = 'level K7: the same with two groups of levels, the first on beliefs that never change';
try
    c = switching_run(here, T());
    c.expectations.types = {T('name', 'RE', 'kind', 're'), T('name', 'FX', 'kind', 'plm', 'update', 'fixed'), ...
        T('name', 'LS', 'kind', 'plm'), T('name', 'F1', 'kind', 'level', 'base', 'FX', 'k', 1), ...
        T('name', 'L1', 'kind', 'level', 'base', 'LS', 'k', 1), T('name', 'L2', 'kind', 'level', 'base', 'LS', 'k', 2)};
    res = hetlearn.run(c, 'save', false, 'quiet', true);
    [d, moved, n] = check_run(c, res, 'LS', {'L1', 'L2'});
    [d1, moved1, n1] = check_run(c, res, 'FX', {'F1'});
    s = check_forecast(res, res.cfg.expectations.variables);
    R = add(R, nm, max(d, d1) < 1e-8 && moved > 0.02 && moved1 == 0 && all(s < 1e-10), sprintf(['largest difference %.2g and %.2g in %d and ' ...
        '%d forecasts; coefficients move by up to %.2f and %.2g; aggregates %.2g, IS curve %.2g'], d, d1, n, n1, moved, moved1, s));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'level K7: beliefs taken back by the projection facility: the forecasts of the levels belong to the beliefs in force';
try
    c = switching_run(here, T('gain', T('rule', 'constant', 'value', 0.05), 'projection', T('facility', 'plm_alm')));
    c.expectations.mode = 'fixed_shares';              % everybody of level 1: this economy is not one that gives the levels
    c.expectations.types = {T('name', 'RE', 'kind', 're'), T('name', 'LS', 'kind', 'plm'), ...
        T('name', 'L1', 'kind', 'level', 'base', 'LS', 'k', 1)};
    c.shares.fixed = T('RE', 0, 'LS', 0, 'L1', 1);
    res = hetlearn.run(c, 'save', false, 'quiet', true);
    e = cellfun(@(s) double(str2dat(s)), res.events.date(strcmp(res.events.type, 'projection_alm')));
    at = find(arrayfun(@(t) any(abs(e - double(t)) < 1e-6), res.dates.record));
    d = check_run(c, res, 'LS', {'L1'}, unique([at(:); at(:) + 1]));
    b = T();
    for x = {'y', 'pie'}                               % the beliefs of the quarter before are in force again
        q = res.learning.([x{1} '__LS']).(['beta_' x{1} '__LS']);
        b.(x{1}) = max(abs(q(res.dates.record(at)) - q(res.dates.record(at) - 1)));
    end
    R = add(R, nm, numel(at) > 0 && d < 1e-8 && b.y == 0 && b.pie == 0, sprintf('%d quarters in which the beliefs went back; largest difference %.2g', ...
        numel(at), d));
catch err
    R = add(R, nm, false, where(err));
end
end


function R = uses(R, here)
nm = 'level K8: toy, shock decomposition with levels: components add up and rebuild the paths';
try
    c = switching_run(here, T());
    res = hetlearn.run(c, 'save', false, 'quiet', true);
    o = hetlearn.load_options(c);
    spec = hetlearn.load_spec(o.model);
    [m, info] = hetlearn.load_model(spec, o);
    D = hetlearn.decompose(res, {'pie', 'y'}, [], T('save', false, 'quiet', true, 'model', T('spec', spec, 'm', m, 'info', info)));
    R = add(R, nm, D.check.additivity_maxerr < 1e-10 && D.check.recon_maxerr < 1e-8, sprintf('additivity %.2g, paths %.2g', ...
        D.check.additivity_maxerr, D.check.recon_maxerr));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'level K8: toy, density forecast with levels: every draw = a run with its shocks';
try
    q0 = {'e_g', 'e_u'};
    c.density = T('enabled', true, 'shocks', {q0}, 'ndraws', 3, 'seed', 3, 'keep_draws', true);
    r1 = hetlearn.run(c, 'save', false, 'quiet', true);
    E = r1.density.draws.shocks;
    d = 0;
    hz = r1.dates.horizon;
    for i = 1:2
        q = rmfield(c, 'density');
        q.id = 'level_draw';
        for s = 1:2
            q.shocks.add{end + 1} = {q0{s}, hz, reshape(E(:, s, i), [], 1)};
        end
        r2 = hetlearn.run(q, 'save', false, 'quiet', true);
        for x = {'obs_pie', 'obs_y'}
            d = max([d; abs(r1.density.draws.series.(x{1})(:, i) - r2.paths.(x{1})(hz))]);
        end
    end
    col = any(strcmp(r1.density.events.Properties.VariableNames, 'projection_level'));
    R = add(R, nm, d < 1e-9 && col, sprintf('largest difference %.2g; event column projection_level %d', d, col));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'level K9: toy, start at the learning equilibrium: the beliefs are the moments of the economy with these beliefs and levels';
try
    c = switching_run(here, T());
    c.expectations.mode = 'fixed_shares';
    c.shares.fixed = T('RE', 0.6, 'LS', 0.2, 'L1', 0.1, 'L2', 0.1, 'L3', 0);
    c.beliefs.init.method = 'equilibrium';
    o = hetlearn.load_options(c);
    spec = hetlearn.load_spec(o.model);
    [m, info] = hetlearn.load_model(spec, o);
    ctx = T('opts', o, 'spec', spec, 'info', info, 'sys', info.sys, 'learnVars', {info.learnVars});
    [S, ctx] = hetlearn.engine.state_init(ctx, m, []);
    d = 0;
    w = 0;
    n = T();
    for x = ctx.learnVars
        n.(x{1}) = cellfun(@(k) c.shares.fixed.(k), ctx.nt.byvar.(x{1}).names);
    end
    P = hetlearn.engine.facility('params', ctx.sys, S.phi, ctx.learnVars, n, S.levels);
    ms = solve(assign(ctx.nt.level_model, P));
    for x = ctx.learnVars
        g = double(acf(ms, 'order', 1, 'select', x));
        p = S.phi.([x{1} '__LS']);
        d = max([d, abs(p(2) - g(2)/g(1)), abs(p(1))]);
        w = max(w, abs(p(2) - start_ar1(ctx, x{1})));
    end
    [lev, why] = hetlearn.engine.levels('at', ctx, S.phi);
    e = max(abs(lev.L2.pie - S.levels.L2.pie));
    R = add(R, nm, d < 1e-7 && e < 1e-12 && isempty(why) && w > 0.01, sprintf(['largest distance to the moments %.2g; levels computed at ' ...
        'these beliefs %.2g; the RE beliefs are up to %.2f away'], d, e, w));
catch err
    R = add(R, nm, false, where(err));
end
end


function b = start_ar1(ctx, x)
% autocorrelation of x under rational expectations
o = ctx.opts;
c = T('id', 'level_re', 'model', o.model, 'model_params', o.model_params);
c.expectations = T('mode', 'rational');
o = hetlearn.load_options(c);
m = hetlearn.load_model(hetlearn.load_spec(o.model), o);
g = double(acf(m, 'order', 1, 'select', {x}));
b = g(1, 1, 2)/g(1, 1, 1);
end


function c = switching_run(here, more)
c = toy_base(here);
c.id = 'level_run';
c.expectations.types = [{T('name', 'RE', 'kind', 're'), T('name', 'LS', 'kind', 'plm')}, levels_on('LS', 1:3)];
c.gain = T('rule', 'constant', 'value', 0.02);
c.switching.intensity = 0.25;
for f = fieldnames(more)'
    if strcmp(f{1}, 'expectations')
        for g = fieldnames(more.expectations)'
            c.expectations.(g{1}) = more.expectations.(g{1});
        end
    else
        c.(f{1}) = more.(f{1});
    end
end
end


function R = add_run(R, nm, here, more)
try
    c = switching_run(here, more);
    res = hetlearn.run(c, 'save', false, 'quiet', true);
    [d, moved, n] = check_run(c, res);
    s = check_forecast(res, res.cfg.expectations.variables);
    e = sum(strcmp(res.events.type, 'projection_level'));
    R = add(R, nm, d < 1e-8 && moved > 0.02 && all(s < 1e-10), sprintf(['largest difference %.2g in %d forecasts; coefficients move by up ' ...
        'to %.2f; aggregates %.2g, IS curve %.2g; %d of %d events are of the levels'], d, n, moved, s, e, height(res.events)));
catch err
    R = add(R, nm, false, where(err));
end
end


function [d, moved, n] = check_run(c, res, base, names, quarters)
% the recorded forecasts of the levels names (1, 2, ...) on the AR(1) learners base against by_hand at the beliefs recorded one
% quarter earlier; quarters: places in res.dates.record
rd = res.dates.record;
if nargin < 3
    base = 'LS';
    names = {'L1', 'L2', 'L3'};
end
if nargin < 5
    quarters = [2:6, 20:25:numel(rd) - 12, numel(rd) - 11:numel(rd)];
end
ctx = agents(c);
two = strcmp(c.expectations.types{end}.kind, 'level') && isfield(c.expectations, 're_info') && strcmp(c.expectations.re_info, 'lagged');
st = ctx.nt.levels(strcmp({ctx.nt.types([ctx.nt.levels.base]).name}, base)).states;
d = 0;
n = 0;
first = [];
moved = 0;
for j = reshape(quarters(quarters > 1 & quarters <= numel(rd)), 1, [])
    t = rd(j);
    phi = T();
    for x = ctx.learnVars
        L = res.learning.([x{1} '__' base]);
        phi.([x{1} '__' base]) = [L.(['alpha_' x{1} '__' base])(t - 1); L.(['beta_' x{1} '__' base])(t - 1)];
    end
    for k = 1:numel(names)
        w = by_hand(ctx, phi, base, k);
        for x = ctx.learnVars
            f = w.(x{1})(1);
            for i = 1:numel(st)
                [~, v, l] = hetlearn.plm.anchor_names('x', st(i));
                f = f + w.(x{1})(1 + i)*res.paths.(v{1})(t - l - two);
            end
            d = max(d, abs(f - res.learning.(x{1}).(['f_' names{k}])(t)));
            n = n + 1;
        end
        if k == 1
            v = struct2cell(w);
            v = vertcat(v{:});
            if isempty(first)
                first = v;
            end
            moved = max([moved; abs(v - first)]);
        end
    end
end
end


function s = check_forecast(res, lv)
% [aggregates, IS curve]: the forecast quarters satisfy sum of shares times forecasts, and the IS curve of the toy model
hz = res.dates.horizon;
P = res.paths;
s = [0 0];
for v = reshape(cellstr(lv), 1, [])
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
back = cd(fullfile(fileparts(mfilename('fullpath')), 'toy_nk'));
q = nk3_params();
cd(back);
is = P.y(hz) - (P.y_exp1(hz)/(1 + q.h) + q.h/(1 + q.h)*P.y(hz - 1) ...
    - (1 - q.h)/(q.sig*(1 + q.h))*(P.r(hz) - P.pie_exp1(hz)) + P.g(hz));
s(2) = max(abs(is));
end


% =========================================================================================
function R = estimate(R, here)
nm = 'level K10: toy, log likelihood of hetlearn.estimate with levels = the one of hetlearn.run (< 1e-7)';
try
    s = RandStream('mt19937ar', 'Seed', 5);
    c = T('id', 'level_estimation', 'model', fullfile(here, 'toy_nk'), 'model_params', '');
    c.expectations = T('mode', 'switching', 'variables', {{'y', 'pie'}});
    c.expectations.types = [{T('name', 'RE', 'kind', 're'), T('name', 'LS', 'kind', 'plm')}, levels_on('LS', 1:2)];
    c.gain = T('rule', 'constant', 'value', 0.02);
    c.switching.intensity = 0.25;
    c.estimation.sample = [qq(2000, 1), qq(2029, 4)];
    c.estimation.presample = 4;
    c.estimation.params = {
        'kap',                 'gamma',     0.05, 0.02, [], [], []
        'std_e_u',             'inv_gamma', 0.5,  2,    [], [], []
        'gain.value',          'gamma',     0.02, 0.01, 0,  0.2, []
        'switching.intensity', 'gamma',     0.25, 0.1,  0,  [], []};
    E = hetlearn.estimation.problem(c);
    d = 0;
    tic;
    for k = 1:3
        x = near_start(E, s, 0.5);
        [ll, out] = hetlearn.estimation.likelihood(E, x);
        assert(isempty(out.reason), out.reason);
        d = max(d, abs(ll - run_loglik(c, E, x)));
    end
    t0 = tic;
    hetlearn.estimation.likelihood(E, x);
    t1 = toc(t0);
    c.expectations.types = c.expectations.types(1:2);
    E2 = hetlearn.estimation.problem(c);
    l2 = hetlearn.estimation.likelihood(E2, x);
    R = add(R, nm, d < 1e-7 && abs(ll - l2) > 0.1, sprintf(['largest difference %.2g; log likelihood %.2f, without the levels %.2f; one ' ...
        'evaluation %.2f s'], d, ll, l2, t1));
catch err
    R = add(R, nm, false, where(err));
end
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
c.id = 'level_loglik';
c = hetlearn.estimation.apply(c, E.par, x);
c.history = T('mode', 'kalman');
c.beliefs.init.date = E.loglik_start;
c.forecast = T('origin', E.last, 'horizon', 1);
r = hetlearn.run(c, 'save', false, 'quiet', true);
in = double(r.kalman.dates) >= double(E.loglik_start) - 1e-6 & double(r.kalman.dates) <= double(E.last) + 1e-6;
l = sum(r.kalman.llt(in));
end


% =========================================================================================
function R = options(R, here)
nm = 'level K11: beliefs without a stable level economy go back with the coefficients; at the start and without a facility: an error';
try
    c = switching_run(here, T());
    [ctx, S] = agents(c);
    good = S;
    good.prev = T('phi', S.phi, 'R', S.R, 'levels', S.levels);
    bad = good;
    bad.phi.pie__LS = [0.2; 1.3];
    bad.R.pie__LS = 7*good.R.pie__LS;
    [S1, ev] = hetlearn.engine.levels('compute', ctx, bad, qq(2015, 1));
    back = isequal(S1.phi, good.phi) && isequal(S1.R, good.R) && isequal(S1.levels, good.levels);
    named = isscalar(ev) && strcmp(ev.type, 'projection_level') && contains(ev.detail, 'level 0');
    q = c;
    q.beliefs.update = 'kf';
    [cq, Sq] = agents(q);
    old = T('phi', Sq.phi, 'R', Sq.R, 'levels', Sq.levels, 'kf', Sq.kf);
    Sq.prev = old;
    Sq.phi.pie__LS = [0.2; 1.3];
    Sq.kf.LS.P = 3*Sq.kf.LS.P;
    S2 = hetlearn.engine.levels('compute', cq, Sq, qq(2015, 1));
    back = back && isequal(S2.kf, old.kf) && isequal(S2.phi, old.phi) && isequal(S2.levels, old.levels);
    e1 = expect_id(@() call(@() hetlearn.engine.levels('compute', ctx, bad, [])), 'hetlearn:engine:levelNoSolution');
    ctx.opts.projection.facility = 'none';
    e2 = expect_id(@() call(@() hetlearn.engine.levels('compute', ctx, bad, qq(2015, 1))), 'hetlearn:engine:levelNoSolution');
    c.beliefs = T('update', 'fixed', 'init', T('method', 'user', 'values', T('y__LS', T('alpha', 0, 'beta', 0.5), 'pie__LS', ...
        T('alpha', 0, 'beta', 1.3))));
    c.projection.facility = 'none';
    e3 = expect_id(@() hetlearn.run(c, 'save', false, 'quiet', true), 'hetlearn:engine:levelNoSolution');
    R = add(R, nm, back && named && e1 && e2 && e3, sprintf('back %d, event %d, errors: start %d, no facility %d, run %d', back, named, ...
        e1, e2, e3));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'level K12: options of level types that are errors';
try
    LS = T('name', 'LS', 'kind', 'plm');
    TY = 'hetlearn:options:types';
    UN = 'hetlearn:options:unsupported';
    cases = {
        {LS, T('name', 'A', 'kind', 'level', 'base', 'LS')},                                   TY, 'no k'
        {LS, T('name', 'A', 'kind', 'level', 'base', 'LS', 'k', 1.5)},                         TY, 'k not whole'
        {LS, T('name', 'A', 'kind', 'level', 'base', 'LS', 'k', 0)},                           TY, 'k = 0'
        {LS, T('name', 'A', 'kind', 'level', 'k', 1)},                                         TY, 'no base'
        {LS, T('name', 'A', 'kind', 'level', 'base', 'XX', 'k', 1)},                           TY, 'unknown base'
        {LS, T('name', 'A', 'kind', 'level', 'base', 'LS', 'k', 1), T('name', 'B', 'kind', 'level', 'base', 'A', 'k', 1)}, TY, 'level on a level'
        {LS, T('name', 'A', 'kind', 'level', 'base', 'LS', 'k', 1, 'rule', '0')},              TY, 'level with a rule'
        {LS, T('name', 'A', 'kind', 'plm', 'k', 1)},                                           TY, 'PLM with k'
        {T('name', 'AD', 'kind', 'rule', 'rule', '0.65*x{-1} + 0.35*self{-1}'), T('name', 'A', 'kind', 'level', 'base', 'AD', 'k', 1)}, ...
                                                                                               TY, 'level 0 with self'};
    ok = true(1, size(cases, 1) + 4);
    for i = 1:size(cases, 1)
        c = toy_base(here);
        c.id = 'level_bad';
        c.expectations.types = cases{i, 1};
        ok(i) = expect_id(@() hetlearn.load_options(c), cases{i, 2});
    end
    c.expectations.types = [{LS}, levels_on('LS', 1)];
    c.projection.facility = 'alm';
    ok(end-2) = expect_id(@() hetlearn.load_options(c), UN);
    c.expectations.types{1}.update = 'sac';                % its slope can start above one
    ok(end-3) = expect_id(@() hetlearn.load_options(c), UN);
    c.projection.facility = 'plm_alm';
    hetlearn.load_options(c);
    c.projection.facility = 'alm';
    c.expectations.types{1}.update = 'fixed';              % beliefs that never change need no facility
    hetlearn.load_options(c);
    c.expectations.types{1} = LS;
    c.projection.facility = 'plm_alm';
    c.expectations.transforms = T('kind', 'multiplier', 'value', 0.8);
    ok(end-1) = expect_id(@() hetlearn.load_options(c), UN);
    c = rmfield(c, 'expectations');
    c.expectations = T('mode', 'switching', 'variables', {{'y'}}, 'types', {[{LS}, levels_on('LS', 1)]});
    c.history.mode = 'inversion';
    ok(end) = expect_id(@() hetlearn.load_options(c), UN);
    names = [cases(:, 3)', {'sample autocorrelation without the check of its slope', 'explosive PLM possible', ...
        'with a transform', 'with an inversion'}];
    R = add(R, nm, all(ok), sprintf('%d of %d; not refused: %s', sum(ok), numel(ok), strjoin(names(~ok), ', ')));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'level K13: toy, beliefs from the quarters before learning: economies at the beliefs of the RE model need no solution';
try
    c = switching_run(here, T('param_values', T('phi_pi', 1.84, 'rho_g', 0.973, 'rho_u', 0.842, 'iota', 0.482), ...
        'history', T('mode', 'kalman')));
    e = expect_id(@() call(@() agents(c)), 'hetlearn:engine:levelNoSolution');
    c.beliefs.init = T('method', 'presample', 'date', qq(2006, 1));
    [~, S] = agents(c);
    zero = all(structfun(@(l) all(structfun(@(w) all(w == 0), l)), S.levels));
    res = hetlearn.run(c, 'save', false, 'quiet', true);
    [d, moved, n] = check_run(c, res);
    c.expectations.types{2}.update = 'kf';                 % the filter starts from the same quarters
    r2 = hetlearn.run(c, 'save', false, 'quiet', true);
    d2 = check_run(c, r2);
    R = add(R, nm, e && zero && d < 1e-8 && d2 < 1e-8 && moved > 0.02, sprintf(['no solution at the beliefs of the RE model %d; largest ' ...
        'difference %.2g in %d forecasts, with the Kalman filter %.2g; coefficients move by up to %.2f'], e, d, n, d2, moved));
catch err
    R = add(R, nm, false, where(err));
end
end


% =========================================================================================
function call(f)
[~, ~] = f();
end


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
