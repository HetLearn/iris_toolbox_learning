function varargout = levels(cmd, varargin)
%LEVELS  Forecasts of level-k agents (docs/USER_GUIDE.md section 7.1).
%
%   tf         = hetlearn.engine.levels('on', ctx)
%   nt         = hetlearn.engine.levels('init', nt, m, meta, learnVars)
%   ctx        = hetlearn.engine.levels('solver', ctx)
%   lev        = hetlearn.engine.levels('zero', ctx)
%   [S, ev]    = hetlearn.engine.levels('compute', ctx, S, t)
%   [lev, why] = hetlearn.engine.levels('at', ctx, phi)
%   lev        = hetlearn.engine.levels('of', S)
%   P          = hetlearn.engine.levels('put', P, lev, names)
%   Z          = hetlearn.engine.levels('states', ctx, S, getVal)
%   f          = hetlearn.engine.levels('value', ctx, S, j, x, Z)
%
%   An agent of level k forecasts with the law of motion of the economy in which every agent
%   is of level k - 1 (Evans, Gibbs and McGough, 2025, AEJ: Macroeconomics 17(2)). Level 0 is
%   an ordinary type of expectations.types (field base): a learned PLM, a rule, the RE type or
%   an 're_mean' type. With the beliefs of level 0 at the end of a quarter,
%     economy 0      the model with share 1 on level 0 for every learning variable
%     economy j >= 1 the model with share 1 on a level type whose coefficients are those of level j
%   are solved in turn. In each of them the forecast
%     E_t x_{t+1} = k + C s_t            (expectations.re_info = 'current')
%     E_{t-1} x_{t+1} = k + C s_{t-1}    ('lagged')
%   holds, with s the states of the original model and the lagged variables that level 0
%   uses; k and C of economy j are the coefficients of level j + 1. Variables that do not learn
%   have rational expectations in each of these economies. K solutions per level 0 and quarter,
%   K the highest level on it, by hetlearn.engine.fast_solver, and by IRIS where that one finds no
%   unique stable solution, or with engine.step = 'iris'. The coefficients are parameters of the
%   model, in force in the next quarter like the beliefs they come from.
%
%   With one variable, x_t = d + b E x + ..., and a level 0 that forecasts the constant a, level k
%   forecasts T^k(a), T(a) = d + b a: the levels approach rational expectations if |b| < 1 and
%   move away from them, from one side to the other if b < -1, otherwise. Level k takes no account
%   of news about more than k quarters ahead.
%
%   'on'       true with level types in the run
%   'init'     called by hetlearn.engine.ntypes('init'): the model m that the level economies are
%              solved with and, for every chain of levels nt.levels(c) (hetlearn.load_model: the
%              types with the same level 0), the places of its variables and states in the solution
%   'solver'   ctx.nt.level_fast, the solver for these economies ([] = IRIS). Nothing to do if
%              ctx.fast exists: hetlearn.estimate sets up one solver for all its models
%   'zero'     coefficients of zero for every level type, before beliefs from the quarters ahead of learning exist
%   'compute'  S.levels.<type>.<x> = [k; C'], a column in the order of the states in
%              nt.levels(c).states (0 for a state that the model does not have). t = []: at the
%              start. Later the coefficients are kept if the beliefs of level 0 are those of
%              S.prev, from which they were computed. If an economy has no unique stable solution, all
%              beliefs go back to the ones before this quarter's update, and the coefficients with
%              them (event 'projection_level'); at the start, and with projection.facility =
%              'none', the run stops (error hetlearn:engine:levelNoSolution).
%   'at'       the coefficients at the beliefs phi; why: '' or which economy has no solution
%   'of'       S.levels, [] without level types
%   'put'      the coefficients lev as parameters in the struct P (hetlearn.engine.facility
%              'params'); names.<type>.<x>: their names (ctx.sys.nt.level_names)
%   'states'   the states that the coefficients in force need, by chain; getVal(name, i) = value
%              at t + i
%   'value'    the forecast of x by type j of ctx.nt.types at these states
%
%   See also hetlearn.agent_types, hetlearn.engine.ntypes, hetlearn.engine.update_learning,
%   hetlearn.anchor_coefficients.

switch cmd
    case 'on'
        c = varargin{1};
        varargout{1} = isfield(c, 'nt') && ~isempty(c.nt) && isfield(c.nt, 'levels') && ~isempty(c.nt.levels);
    case 'init'
        varargout{1} = init(varargin{:});
    case 'solver'
        varargout{1} = solver(varargin{:});
    case 'zero'
        varargout{1} = zero_levels(varargin{:});
    case 'compute'
        [varargout{1:2}] = compute(varargin{:});
    case 'at'
        [varargout{1:2}] = at(varargin{:});
    case 'of'
        varargout{1} = [];
        if isfield(varargin{1}, 'levels')
            varargout{1} = varargin{1}.levels;
        end
    case 'put'
        varargout{1} = put(varargin{:});
    case 'states'
        varargout{1} = states(varargin{:});
    case 'value'
        varargout{1} = value(varargin{:});
    otherwise
        error('hetlearn:engine:levels', 'Unknown call hetlearn.engine.levels(''%s'', ...).', cmd);
end
end


% =========================================================================
function nt = init(nt, m, meta, lv)
if ~isfield(nt, 'levels') || isempty(nt.levels)
    return
end
u = userdata(m);
if ~isstruct(u)
    u = struct();
end
u.hetlearn_step = 'iris';                  % no state space of the one-period step for these solutions
nt.level_model = userdata(m, u);
xv = reshape(cellstr(get(m, 'xVector')), 1, []);
xb = reshape(cellstr(get(m, 'xbVector')), 1, []);
C = nt.levels;
[C.rows] = deal([]);
for c = 1:numel(C)
    C(c).nf = numel(xv) - numel(xb);
    [~, C(c).rows] = ismember(lv, xv);     % the first element with the name: the current value
    [~, C(c).cols] = ismember(C(c).states, xb);
    [~, C(c).vars, C(c).lags] = hetlearn.plm.anchor_names('x', C(c).states);
    % model-consistent RE agents with information up to t-1: x_REt2 stands for the forecast of x itself
    C(c).own = zeros(1, numel(lv));
    for i = 1:numel(lv)
        if C(c).lag == 1 && isfield(meta, 're_chain') && isfield(meta.re_chain, lv{i})
            [~, C(c).own(i)] = ismember(meta.re_chain.(lv{i}){2}, xb);
        end
    end
    C(c).rest = setdiff(1:numel(xb), [C(c).cols, C(c).own]);
    C(c).rest_names = xb(C(c).rest);
end
nt.levels = C;
end


function ctx = solver(ctx)
nt = ctx.nt;
if isempty(nt.levels) || isfield(ctx, 'fast') || (isfield(ctx, 'opts') && strcmp(ctx.opts.engine.step, 'iris'))
    return
end
phi = struct();
for e = ctx.sys.eq
    phi.(e.target) = zeros(numel(e.param_names), 1);
end
n = struct();
for x = ctx.learnVars
    n.(x{1}) = zeros(1, numel(nt.byvar.(x{1}).types));
end
P = hetlearn.engine.facility('params', ctx.sys, phi, ctx.learnVars, n, zero_levels(ctx));
[f, ~] = hetlearn.engine.fast_solver('setup', nt.level_model, fieldnames(P));
ok = ~isempty(f);
if ok
    [f, ok] = hetlearn.engine.fast_solver('values', f, nt.level_model);
end
if ok
    ctx.nt.level_fast = f;
end
end


function lev = zero_levels(ctx)
lev = struct();
for L = ctx.nt.levels
    for q = L.types
        for x = ctx.learnVars
            lev.(ctx.nt.types(q).name).(x{1}) = zeros(1 + numel(L.states), 1);
        end
    end
end
end


% =========================================================================
function [S, ev] = compute(ctx, S, t)
ev = struct('date', {}, 'type', {}, 'variable', {}, 'detail', {});
start = isempty(t);
if ~start && same_level0(ctx, S)
    return
end
[lev, why] = at(ctx, S.phi);
if isempty(why)
    S.levels = lev;
    return
end
fac = hetlearn.engine.facility('name', ctx.opts);
if start || strcmp(fac, 'none')
    if start
        when = 'with the initial beliefs';
        what = 'There are no earlier beliefs to go back to.';
    else
        when = sprintf('with the beliefs at the end of %s', char(dat2str(t)));
        what = 'projection.facility = ''none'' restricts nothing.';
    end
    error('hetlearn:engine:levelNoSolution', 'Level-k agents: %s %s. %s', why, when, what);
end
for f = reshape(fieldnames(S.prev), 1, [])
    S.(f{1}) = S.prev.(f{1});
end
ev(1) = struct('date', double(t), 'type', 'projection_level', 'variable', strjoin(ctx.learnVars, ','), 'detail', ...
    [why '; every belief reverted to its value before this period''s update, the forecasts of the levels kept']);
end


function tf = same_level0(ctx, S)
% the beliefs of every level 0 are those from which S.levels were computed
tf = true;
for L = ctx.nt.levels
    b = ctx.nt.types(L.base);
    if isempty(b.sys)
        continue
    end
    for tg = strcat(b.sys.targets, ['__' b.name])
        if ~isequal(S.phi.(tg{1}), S.prev.phi.(tg{1}))
            tf = false;
            return
        end
    end
end
end


% =========================================================================
function [lev, why] = at(ctx, phi)
nt = ctx.nt;
lv = ctx.learnVars;
why = '';
none = zero_levels(ctx);
lev = none;
for L = nt.levels
    top = nt.types(L.slot).name;
    who = L.base;                          % economy 0: everybody is of level 0
    now = none;
    for j = 1:max(L.k)
        n = struct();
        for i = 1:numel(lv)
            n.(lv{i}) = double(nt.byvar.(lv{i}).types == who);
        end
        P = hetlearn.engine.facility('params', ctx.sys, phi, lv, n, now);
        [T, K, flag] = solution(ctx, P);
        if ~isempty(flag)
            why = sprintf('the economy in which every agent is of level %d (level 0: %s) has no unique stable solution (%s)', ...
                j - 1, nt.types(L.base).name, flag);
            return
        end
        F = one_step(T, K, L, lv, j, nt.types(L.base).name);
        for i = 1:numel(lv)
            for q = L.types(L.k == j)
                lev.(nt.types(q).name).(lv{i}) = F(:, i);
            end
            now.(top).(lv{i}) = F(:, i);
        end
        who = L.slot;                      % economy j: everybody forecasts like level j
    end
end
end


function [T, K, flag] = solution(ctx, P)
% [xf; xb]_t = T xb_{t-1} + K + ...; flag: '' or why there is no unique stable solution
flag = '';
pv = cell2mat(struct2cell(P));
if any(~isfinite(pv))
    T = [];
    K = [];
    flag = 'beliefs or coefficients that are not finite';
    return
end
fast = [];
if isfield(ctx, 'fast')
    fast = ctx.fast;
elseif isfield(ctx.nt, 'level_fast')
    fast = ctx.nt.level_fast;
end
if ~isempty(fast)
    [s, ok] = hetlearn.engine.fast_solver('solve', fast, pv);
    if ok
        T = s.T;
        K = s.K;
        return
    end
end
ws = warning('off', 'all');
back = onCleanup(@() warning(ws));
try
    [m, ~, ~, si] = hetlearn.engine.solve_model(assign(ctx.nt.level_model, P), ctx.spec);
    if ~si.iris_ok
        flag = si.flag;
    end
catch err
    flag = err.message;
end
T = [];
K = [];
if isempty(flag)
    [T, ~, K] = sspace(m, 'triangular', false);
    T = T(:, :, 1);
    K = K(:, 1, 1);
end
end


function F = one_step(T, K, L, lv, j, base)
% columns [k; C'] of the forecasts of x_{t+1} with information up to t - L.lag
k = K(L.rows);
C = T(L.rows, :);
if L.lag == 1
    k = k + C*K(L.nf+1:end);
    C = C*T(L.nf+1:end, :);
end
big = max([1; abs(C(:))]);
[worst, w] = max([0, max(abs(C(:, L.rest)), [], 1)]);
if worst > 1e-9*big
    error('hetlearn:engine:levels', ['The forecast of level %d (level 0: %s) loads on %s (coefficient %.3g), a state that ' ...
        'its equation in the model does not have.'], j, base, L.rest_names{w - 1}, worst);
end
own = find(L.own > 0);
if ~isempty(own)
    M = eye(numel(lv));
    M(:, own) = M(:, own) - C(:, L.own(own));
    if ~(rcond(M) > 1e-12)
        error('hetlearn:engine:levels', 'Level %d (level 0: %s): the forecasts of the RE agents do not pin themselves down.', j, base);
    end
    k = M \ k;
    C = M \ C;
end
F = zeros(1 + numel(L.states), numel(lv));
F(1, :) = k';
is = find(L.cols > 0);
F(1 + is, :) = C(:, L.cols(is))';
end


% =========================================================================
function P = put(P, lev, names)
if isempty(lev)
    return
end
for q = reshape(fieldnames(lev), 1, [])
    for x = reshape(fieldnames(lev.(q{1})), 1, [])
        v = lev.(q{1}).(x{1});
        nm = names.(q{1}).(x{1});
        for i = 1:numel(nm)
            P.(nm{i}) = v(i);
        end
    end
end
end


function Z = states(ctx, S, getVal)
C = ctx.nt.levels;
Z = cell(1, numel(C));
for c = 1:numel(C)
    L = C(c);
    need = false(numel(L.states), 1);
    for q = L.types
        for x = ctx.learnVars
            need = need | S.levels.(ctx.nt.types(q).name).(x{1})(2:end) ~= 0;
        end
    end
    Z{c} = zeros(numel(need), 1);
    for i = find(need)'
        Z{c}(i) = getVal(L.vars{i}, -(L.lags(i) + L.lag));
    end
end
end


function f = value(ctx, S, j, x, Z)
z = Z{arrayfun(@(c) any(c.types == j), ctx.nt.levels)};
v = S.levels.(ctx.nt.types(j).name).(x);
i = find(v(2:end));                        % a state that no coefficient needs may be missing in the data
f = v(1) + v(1 + i)'*z(i);
end
