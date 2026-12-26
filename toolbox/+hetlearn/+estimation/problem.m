function E = problem(cfg)
%PROBLEM  The posterior of a scenario's parameters, ready to be evaluated.
%
%   E = hetlearn.estimation.problem(cfg)
%
%   Input
%     cfg   scenario with the option block estimation (docs/USER_GUIDE.md
%           section 8): estimation.params, one row per parameter {name, prior,
%           p1, p2, lower, upper, start}; estimation.database, .sample,
%           .presample. Everything else is read as in hetlearn.run: the model,
%           its parameters (the ones not estimated keep these values), the
%           expectations and the learning options
%
%   Output
%     E     struct for hetlearn.estimation.posterior and .likelihood
%             .opts      merged options of the evaluations
%             .spec, .info, .m   model package and the model at the start values
%             .rational  true: every agent rational, constant coefficients
%             .par       struct array by parameter: .name, .kind ('model' |
%                        'option'), .ref (place in the option tree), .prior
%                        (hetlearn.estimation.prior), .lower, .upper, .start,
%                        .log_mass (log of the prior mass inside the bounds),
%                        .scale (half the distance between the 16th and 84th
%                        percentiles of the prior inside the bounds)
%             .names, .lower, .upper, .start, .scale   the same as columns
%             .dates, .first, .loglik_start, .last   quarters of the filter; the
%                        likelihood sums over loglik_start .. last
%             .observables, .Y   data (rows = measurement variables)
%             .n_obs     observations that enter the likelihood
%             .G, .ctx, .H, .fast   what the filter needs (hetlearn.engine)
%             .key       hash of everything that determines the posterior
%             .data_key  hash of the data and quarters of the likelihood
%
%   The likelihood is the one of history.mode = 'kalman' whatever history.mode the
%   scenario has: one-step prediction errors of the actual law of motion, with the
%   beliefs and shares of each quarter formed from data up to the quarter before.
%   With expectations.mode = 'rational' it is the usual Kalman filter likelihood
%   of the rational-expectations model. Learning starts after the presample, so
%   beliefs.init.date must be empty or that quarter.
%
%   Not supported: nonlinear models, policy.mode = 'ramsey', beliefs.init.method =
%   'training_ols' and history.kalman.init = 'smoothed' (both need a smoothed
%   history, which changes with the parameters and uses later data). To estimate the
%   initial beliefs on the quarters before learning starts use 'presample'. Social
%   learning needs beliefs.social.agents = Inf: with simulated agents the likelihood
%   is not a smooth function of the parameters (warning hetlearn:estimate:agents).
%
%   See also hetlearn.estimate, hetlearn.estimation.posterior.

ID = 'hetlearn:estimation:problem';
opts = hetlearn.load_options(cfg);
e = opts.estimation;
if isempty(e.params)
    error(ID, ['Nothing to estimate: estimation.params is empty. It has one row per parameter, e.g. ' ...
        'cfg.estimation.params = {''kappa'', ''beta'', 0.05, 0.025}.']);
end
if isempty(opts.model)
    error(ID, 'cfg.model must be set.');
end
if strcmp(opts.policy.mode, 'ramsey')
    error(ID, 'policy.mode = ''ramsey'' cannot be estimated; the likelihood uses the policy rule of the model.');
end
rational = strcmp(opts.expectations.mode, 'rational') || isempty(opts.expectations.variables);
if ~rational
    if strcmp(opts.beliefs.init.method, 'training_ols')
        error(ID, ['beliefs.init.method = ''training_ols'' takes the initial beliefs from a smoothed history. Use ' ...
            '''presample'', which takes them from the filtered values of the quarters before learning starts, ' ...
            '''re_moments'', ''equilibrium'' or ''user''.']);
    elseif strcmp(opts.history.kalman.init, 'smoothed')
        error(ID, 'history.kalman.init = ''smoothed'' starts from a smoothed state; the likelihood needs ''stochastic''.');
    elseif ~logical(opts.history.learn)
        error(ID, 'history.learn = false: the likelihood of a model with learning needs history.learn = true.');
    end
    how = [{opts.beliefs.update}, {opts.expectations.types.update}];
    if any(strcmp(how(~cellfun(@isempty, how)), 'social')) && isfinite(opts.beliefs.social.agents)
        warning('hetlearn:estimate:agents', ['beliefs.social.agents = %d: with simulated agents the likelihood jumps when a ' ...
            'parameter changes a little, because other agents win the comparisons, and the search for the mode and the ' ...
            'Hessian are not reliable. Use beliefs.social.agents = Inf for the estimation.'], opts.beliefs.social.agents);
    end
end

% ---- model package, data, dates ------------------------------------------------------------------
spec = hetlearn.load_spec(opts.model);
if ~logical(spec.linear)
    error(ID, 'Model %s is nonlinear; only linear models can be estimated.', spec.name);
end
if ~isempty(e.database)
    spec.database = e.database;
end
data = hetlearn.load_database(spec);
[first, last, t0] = hetlearn.estimation.sample(opts, spec);
if double(t0) > double(last)
    error(ID, 'estimation.presample = %d leaves no quarter of the sample %s-%s for the likelihood.', e.presample, ...
        txt(first), txt(last));
end
d0 = opts.beliefs.init.date;
if ~isempty(d0) && abs(double(d0(1)) - double(t0)) > 1e-6
    error(ID, ['beliefs.init.date is %s, but in an estimation learning starts after the presample, in %s. Leave ' ...
        'beliefs.init.date empty and set estimation.sample and estimation.presample.'], txt(d0(1)), txt(t0));
end

% ---- options of the evaluations: the Kalman history and nothing of the forecast stage ---------------------
def = hetlearn.defaults();
for f = {'conditions', 'density', 'shocks', 'compare_with'}
    opts.(f{1}) = def.(f{1});
end
opts.history = def.history;
opts.history.mode = 'kalman';
opts.engine.step = 'fast';
opts.forecast.origin = last;
opts.beliefs.init.date = t0;
if rational
    opts.expectations.re_variant = 'model_consistent';    % the same solution as 'anchored' when all agents are RE
end

% ---- model at the values of the scenario, estimated parameters -----------------------------------------------
[m, info] = hetlearn.load_model(spec, opts);
if ~rational && e.presample < info.sys.maxlag
    error(ID, ['estimation.presample = %d is shorter than the %d lag(s) of the perceived law of motion; the first ' ...
        'update of the beliefs needs them.'], e.presample, info.sys.maxlag);
end
if ~rational && strcmp(opts.beliefs.init.method, 'presample')
    k = info.sys.maxlag + max(arrayfun(@(q) numel(q.param_names), info.sys.eq));
    if e.presample < k
        error(ID, ['estimation.presample = %d is too short for beliefs.init.method = ''presample'': the regressions of the ' ...
            'perceived laws of motion need at least %d quarters, and many more for reasonable beliefs.'], e.presample, k);
    end
end
par = read_rows(e.params, opts, info, rational);
if rational
    fixed = 'the rational-expectations solution';
else
    fixed = 'the model with learning';
end
x0 = [par.start]';
o1 = hetlearn.estimation.apply(opts, par, x0);
A = hetlearn.agent_types(o1);
try
    if ~rational && A.engine && (~isfield(info, 'nt') || isempty(info.nt))
        % an estimated switching.inertia that is zero in the scenario puts RE and BR on the path for several types
        [m, info] = hetlearn.load_model(spec, o1);
    else
        [m, info] = hetlearn.load_model(spec, o1, 'base', info);
    end
catch err
    error(ID, 'No model at the start values (%s): %s\nStart values: %s.', fixed, err.message, listed(par, x0));
end

% ---- what the filter needs once ---------------------------------------------------------------------------------
H = struct('range', first:last, 'data', data, 'smooth', struct());
ctx = struct('opts', o1, 'spec', spec, 'info', info, 'results_dir', tempdir, 'quiet', true);
ctx.sys = info.sys;
ctx.learnVars = info.learnVars;
ctx.xList = info.xList;
ctx.yList = info.yList;
ctx.eList = info.eList;
ctx.origin = last;
ctx.init_date = t0;
u = userdata(m);
u.hetlearn_step = 'fast';
m = userdata(m, u);
E = struct();
E.opts = opts;
E.spec = spec;
E.info = info;
E.rational = rational;
E.par = par;
E.names = {par.name}';
E.lower = [par.lower]';
E.upper = [par.upper]';
E.start = x0;
E.scale = [par.scale]';
E.first = first;
E.loglik_start = t0;
E.last = last;
E.H = H;
E.fast = [];
E.fast_why = '';
if ~rational
    ctx.blocks = hetlearn.plm.blocks(ctx.sys);
    ctx.fast = [];                                         % no fast solver yet
    [S, ctx] = hetlearn.engine.state_init(ctx, m, H);      % share groups, agent types
    P = hetlearn.engine.facility('params', ctx.sys, S.phi, ctx.learnVars, re_shares(ctx), ...
        hetlearn.engine.levels('of', S));
    [E.fast, E.fast_why] = hetlearn.engine.fast_solver('setup', m, fieldnames(P));
end
E.G = hetlearn.engine.kalman_history('prepare', ctx, H, m);
E.ctx = ctx;
E.m = m;
E.dates = E.G.dates;
E.observables = E.G.yl;
E.Y = E.G.Y;
in = E.G.nPre+1:E.G.nT;
E.n_obs = nnz(isfinite(E.Y(:, in)));
none = E.observables(all(~isfinite(E.Y(:, in)), 2));
if ~isempty(none)
    error(ID, 'No data for %s in %s-%s (%s).', strjoin(none, ', '), txt(t0), txt(last), spec.database);
end
for k = [1, E.G.nT]
    if all(~isfinite(E.Y(:, k)))
        error(ID, 'No observable has data in %s, the %s quarter of the sample (%s).', txt(E.dates(k)), ...
            pick(k == 1, 'first', 'last'), spec.database);
    end
end
E.data_key = hetlearn.util.md5([unicode2native(strjoin(E.observables, ','), 'UTF-8'), ...
    typecast(reshape(double([double(E.dates); E.Y]), 1, []), 'uint8'), typecast(double(E.G.nPre), 'uint8')]);
E.key = problem_key(E, info);
end


% =========================================================================
function par = read_rows(T, opts, info, rational)
ID = 'hetlearn:estimation:params';
n = size(T, 1);
T(:, end+1:7) = {[]};
% the parameters of the package and the standard deviations of its shocks; beliefs, shares and the other
% parameters that the toolbox adds to the model file are not in the package's parameter function
known = [intersect(fieldnames(info.package_params), info.pList); strcat('std_', reshape(info.eList, [], 1))];
par = struct('name', {}, 'kind', {}, 'ref', {}, 'prior', {}, 'lower', {}, 'upper', {}, 'start', {}, ...
    'log_mass', {}, 'scale', {});
for i = 1:n
    name = T{i, 1};
    if ~(ischar(name) || isstring(name)) || isempty(char(name))
        error(ID, 'estimation.params, row %d: the first column must be the name of a parameter or option.', i);
    end
    name = char(name);
    where = sprintf('estimation.params, %s: ', name);
    p = struct('name', name, 'kind', 'model', 'ref', [], 'prior', [], 'lower', NaN, 'upper', NaN, 'start', NaN, ...
        'log_mass', 0, 'scale', NaN);
    if any(strcmp({par.name}, name))
        error(ID, '%sthe parameter has two rows.', where);
    end
    try
        p.prior = hetlearn.estimation.prior('new', T{i, 2:4});
    catch err
        error(ID, '%s%s', where, err.message);
    end

    % value in this run
    if ~contains(name, '.')
        if ~any(strcmp(known, name))
            [~, f, x] = fileparts(info.meta.source_file);
            error(ID, ['%sno such parameter. A name is a parameter of %s, std_<shock>, or the path of an option that ' ...
                'holds a number, such as gain.value.'], where, [f x]);
        end
        if isfield(info.params, name)
            x = info.params.(name);
        else
            x = NaN;                       % not in the package's parameter function
        end
    else
        if rational
            error(ID, ['%sthe option has no effect with expectations.mode = ''rational'' (every agent has rational ' ...
                'expectations).'], where);
        end
        p.kind = 'option';
        [p.ref, x] = option_ref(opts, name, where);
    end

    % bounds: inside the support of the prior
    lo = p.prior.lower;
    hi = p.prior.upper;
    for k = 5:7
        v = T{i, k};
        if ~(isempty(v) || isnumeric(v) && isscalar(v) && isreal(v) && ~isnan(v))
            error(ID, '%slower, upper and start must be numbers or [].', where);
        end
    end
    if ~isempty(T{i, 5})
        lo = max(lo, double(T{i, 5}));
    end
    if ~isempty(T{i, 6})
        hi = min(hi, double(T{i, 6}));
    end
    if ~(lo < hi)
        error(ID, '%sthe bounds [%g, %g] leave no values inside the support of the prior.', where, lo, hi);
    end
    p.lower = lo;
    p.upper = hi;
    u = hetlearn.estimation.prior('cdf', p.prior, [lo, hi]);
    mass = u(2) - u(1);
    if ~(mass > 1e-10)
        error(ID, '%sthe prior has no mass between the bounds %g and %g.', where, lo, hi);
    end
    p.log_mass = log(mass);
    q = hetlearn.estimation.prior('quantile', p.prior, u(1) + mass*[0.16 0.5 0.84]);
    p.scale = (q(3) - q(1))/2;

    % start value
    inside = @(v) isfinite(v) && v > lo && v < hi;
    if ~isempty(T{i, 7})
        p.start = double(T{i, 7});
        if ~inside(p.start)
            error(ID, '%sthe start value %g is not between the bounds %g and %g.', where, p.start, lo, hi);
        end
    elseif inside(x)
        p.start = x;
    elseif inside(p.prior.mean)
        p.start = p.prior.mean;
    else
        p.start = q(2);
    end
    if strcmp(p.kind, 'option')
        check_option(opts, p, where);
    end
    par(end+1) = p; %#ok<AGROW>
end
end


function [ref, x] = option_ref(opts, name, where)
% 'expectations.transforms(1).value' -> the index for subsref and subsasgn, and the number it holds
ID = 'hetlearn:estimation:params';
ref = hetlearn.estimation.option_path(name);
if isempty(ref)
    error(ID, ['%san option that is estimated must be a number in gain, switching, shares, beliefs.kf, ' ...
        'beliefs.social or expectations.transforms, e.g. gain.value or expectations.transforms(1).value. The fields of a single agent ' ...
        'type (expectations.types) cannot be estimated.'], where);
end
try
    x = subsref(opts, ref);
catch
    error(ID, '%sthis run has no such option.', where);
end
if ~(isnumeric(x) && isscalar(x) && isreal(x) && isfinite(x))
    error(ID, '%sthe option holds no number in this run; set it in the scenario first.', where);
end
x = double(x);
end


function check_option(opts, p, where)
% every value between the bounds must be one that hetlearn.load_options accepts
d = 1e-9*max(1, p.scale);
v = [p.lower + d, p.upper - d, p.start];
if ~isfinite(p.lower)
    v(1) = -1e6*max(1, p.scale);
end
if ~isfinite(p.upper)
    v(2) = 1e6*max(1, p.scale);
end
ws = warning('off', 'hetlearn:options:noEffect');
back = onCleanup(@() warning(ws));
for k = 1:3
    try
        hetlearn.load_options(subsasgn(opts, p.ref, v(k)));
    catch err
        error('hetlearn:estimation:params', ['%sthe bounds [%g, %g] allow values that the option does not take (%s). ' ...
            'Set lower and upper in columns 5 and 6 of its row.'], where, p.lower, p.upper, err.message);
    end
end
end


function n1m = re_shares(ctx)
% every variable's share 1 on the RE agents
n1m = struct();
for i = 1:numel(ctx.learnVars)
    x = ctx.learnVars{i};
    if isfield(ctx, 'nt') && ~isempty(ctx.nt)
        b = ctx.nt.byvar.(x);
        v = zeros(1, numel(b.types));
        v(b.re_pos) = 1;
        n1m.(x) = v;
    else
        n1m.(x) = 1;
    end
end
end


function k = problem_key(E, info)
% Everything that determines the posterior: options, model file, calibrated values, data, priors and bounds.
% The first entry changes when the toolbox's likelihood does.
o = E.opts;
drop = {'id', 'title', 'description', 'model', 'forecast', 'estimation', 'compare_with', 'report', 'density', ...
    'conditions', 'shocks', 'history', 'engine'};
o = rmfield(o, drop(isfield(o, drop)));
o.beliefs.init.date = [];                  % the dates are in data_key
T = [{E.par.name}; {E.par.kind}; num2cell([E.par.lower]); num2cell([E.par.upper])];
for i = 1:numel(E.par)
    T{5, i} = E.par(i).prior.shape;
    T{6, i} = [E.par(i).prior.p1, E.par(i).prior.p2];
end
c = {'likelihood 1', jsonencode(o), info.model_hash, jsonencode(info.package_params), E.data_key, ...
    jsonencode(cellfun(@as_text, T, 'UniformOutput', false))};
k = hetlearn.util.md5(strjoin(c, '|'));
end


function s = as_text(v)
if isnumeric(v)
    s = sprintf('%.17g ', v);
else
    s = char(v);
end
end


function s = listed(par, x)
c = arrayfun(@(i) sprintf('%s = %.6g', par(i).name, x(i)), 1:numel(par), 'UniformOutput', false);
s = strjoin(c, ', ');
end


function s = txt(d)
s = char(dat2str(d));
end


function v = pick(c, a, b)
if c
    v = a;
else
    v = b;
end
end
