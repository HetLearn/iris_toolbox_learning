function S = start_beliefs(ctx, S, m, H, db, range)
%START_BELIEFS  What belongs to the initial beliefs: states of SAC and Kalman-filter learning, level-k forecasts,
%               the first past forecasts of rules.
%
%   S = hetlearn.engine.start_beliefs(ctx, S, m, H)
%   S = hetlearn.engine.start_beliefs(ctx, S, m, H, db, range)
%
%   Called once the initial beliefs S.phi, S.R are known (hetlearn.engine.state_init; with
%   beliefs.init.method = 'presample' again when learning starts, with the databank db of the quarters
%   range that the beliefs come from; the first call then leaves the beliefs as they are, since no agent
%   uses them, and sets the coefficients of the levels to zero). Types that learn by least squares, or not
%   at all, are left as they are.
%
%   'sac'  The PLM must be an AR(1) with a constant (error hetlearn:rls:sacPlm). Beliefs from data
%          ('training_ols', 'presample') are the sample mean, variance and autocorrelation of the training
%          sample in place of the least-squares coefficients; with 'user' the mean is alpha/(1 - beta).
%   'kf'   S.kf.<type>, the state of the Kalman filter (hetlearn.rls.kf), and S.R, the covariance matrices of the
%          coefficients. The joint moments of the PLM equations are those of the economy or the
%          sample behind the initial beliefs: the RE solution m ('re_moments', 'user'), the model at the
%          learning equilibrium ('equilibrium') or the training sample.
%   Level-k types: S.levels, their forecasts from the initial beliefs of level 0 (hetlearn.engine.levels).
%   Rules with both terms self{-k} and mean: S.fh0.<x>.<type>. Before its first forecast in the run a rule
%          takes its own past forecasts from the databank of the RE filter, in which every belief is
%          zero. S.fh0 is what the initial mean belief adds to them, a constant because the rule is linear.
%          Not with history.mode = 'kalman', whose filter runs the rule with the belief itself.
%
%   See also hetlearn.engine.state_init, hetlearn.rls.sac, hetlearn.rls.kf, hetlearn.init.joint_moments,
%   hetlearn.engine.levels.

if nargin < 5
    db = [];
    range = [];
end
later = isempty(db) && strcmp(ctx.opts.beliefs.init.method, 'presample');
if ~later
    S = recursions(ctx, S, m, H, db, range);
end
if hetlearn.engine.levels('on', ctx)
    if later
        S.levels = hetlearn.engine.levels('zero', ctx);
    else
        S = hetlearn.engine.levels('compute', ctx, S, []);
    end
end
S = past_forecasts(ctx, S);
end


% =========================================================================
function S = past_forecasts(ctx, S)
% S.fh0: what the initial mean belief a adds to the past forecasts of a rule in the RE databank. With f_t = c0 + cm*mean +
% sum_k c_k f_{t-k} + (data) and the filter's start in the steady state this is cm*a/(1 - sum_k c_k) in every quarter (a rule
% that is explosive by itself has no stable model solution and stops in hetlearn.load_model)
if ~isfield(ctx, 'nt') || isempty(ctx.nt) || strcmp(ctx.opts.history.mode, 'kalman')
    return
end
for i = 1:numel(ctx.learnVars)
    x = ctx.learnVars{i};
    for j = reshape(ctx.nt.byvar.(x).types, 1, [])
        ty = ctx.nt.types(j);
        if ~strcmp(ty.kind, 'rule') || ty.self_maxlag == 0 || isempty(ty.rule.(x).mean_param)
            continue
        end
        tm = ty.rule.(x).terms;
        v0 = zeros(numel(tm), 1);
        for q = find(strcmp({tm.kind}, 'param'))
            v0(q) = ty.rule.(x).param_values.(tm(q).name);
        end
        c = 0;                                          % sum of the c_k
        cm = 0;
        for q = find(ismember({tm.kind}, {'self', 'mean'}))
            v = v0;
            v(q) = 1;
            w = ty.fn.(x)(v) - ty.fn.(x)(v0);           % the coefficient of the term
            if strcmp(tm(q).kind, 'mean')
                cm = cm + w;
            else
                c = c + w;
            end
        end
        S.fh0.(x).(ty.name) = cm*S.phi.([x '__' ty.name])(1)/(1 - c);
    end
end
end


% =========================================================================
function S = recursions(ctx, S, m, H, db, range)
% the states of the types that learn sample autocorrelations or with the Kalman filter
o = ctx.opts;
if isfield(ctx, 'nt') && ~isempty(ctx.nt)
    T = ctx.nt.types;
    T = T(~cellfun(@isempty, {T.sys}));
    sy = {T.sys};
    how = {T.update};
    names = {T.name};
    tag = strcat('__', names);
else
    sy = {ctx.sys};
    how = {o.beliefs.update};
    names = {'BR'};
    tag = {''};
    if isempty(ctx.sys.eq)
        return
    end
end
if ~any(ismember(how, {'sac', 'kf'}))
    return
end
method = o.beliefs.init.method;
if strcmp(method, 'training_ols')
    db = hetlearn.engine.history_db(o, H);
    range = hetlearn.util.to_dates(o.beliefs.init.training_range);
end
range = reshape(range, 1, []);
if numel(range) == 2
    range = range(1):range(2);
end
for j = 1:numel(sy)
    tg = {sy{j}.eq.target};
    key = strcat(tg, tag{j});
    switch how{j}
        case 'sac'
            hetlearn.rls.sac('check', sy{j}, type_text(names{j}, tag{j}));
            for q = 1:numel(tg)
                if ~isempty(db)
                    x = double(db.(tg{q})(range(1)-1:range(end)));
                    [S.phi.(key{q}), S.R.(key{q})] = hetlearn.rls.sac('sample', x(:, 1));
                elseif strcmp(method, 'user')
                    [S.phi.(key{q}), S.R.(key{q})] = hetlearn.rls.sac('start', S.phi.(key{q}), S.R.(key{q}));
                end
            end
        case 'kf'
            if ~isempty(db)
                M = hetlearn.init.joint_moments(db, sy{j}, range);
            else
                if strcmp(method, 'equilibrium')
                    m = at_beliefs(ctx, S, m);
                    method = '';                  % once for all types
                end
                M = hetlearn.init.joint_moments(m, sy{j});
            end
            [S.kf.(names{j}), R] = hetlearn.rls.kf('start', S.phi, key, M, o.beliefs.kf);
            for q = 1:numel(key)
                S.R.(key{q}) = R.(key{q});
            end
    end
end
end


function m = at_beliefs(ctx, S, m)
% the model with the beliefs and the shares in S
if hetlearn.engine.levels('on', ctx)
    S = hetlearn.engine.levels('compute', ctx, S, []);
end
P = hetlearn.engine.facility('params', ctx.sys, S.phi, ctx.learnVars, hetlearn.engine.shares_for_mode(ctx, S), ...
    hetlearn.engine.levels('of', S));
[m, ok, msg] = hetlearn.engine.solve_model(assign(m, P), ctx.spec);
if ~ok
    error('hetlearn:init:equilibrium', 'No solution with the beliefs of the learning equilibrium: %s', msg);
end
end


function s = type_text(name, tag)
s = '';
if ~isempty(tag)
    s = sprintf(' (type %s)', name);
end
end
