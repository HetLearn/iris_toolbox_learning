function est = estimate(cfg, varargin)
%ESTIMATE  Bayesian estimation of a scenario's parameters: posterior mode, chains, marginal likelihood.
%
%   est = hetlearn.estimate(cfg)
%   est = hetlearn.estimate(cfg, 'save', false, 'results_dir', folder, 'quiet', true)
%   hetlearn.estimate(cfg, 'part', 'chain', 'number', 2)
%
%   Input
%     cfg   scenario (docs/USER_GUIDE.md section 8). estimation.params lists the
%           parameters, their priors, bounds and start values: any parameter of
%           the model, the standard deviations of the shocks, and options that
%           hold a number, such as gain.value or switching.intensity. The model,
%           the other parameters and the expectations are those of the scenario
%   Options
%     'save'         write results_dir/<id>/ (default true)
%     'results_dir'  parent folder of the results (default <root>/results)
%     'quiet'        no progress lines (default false)
%     'redo'         true: start again, with 'part' only that piece; false
%                    (default): work of an earlier call that has the same model,
%                    data, priors and settings is used
%     'part', 'number'   only one piece of the work, e.g. in a MATLAB session of its
%                    own: 'search' (search number k for the mode), 'hessian' (after
%                    every search), 'chain' (chain number k, after the Hessian). A
%                    later call without 'part' uses the pieces and adds what is
%                    missing. Needs 'save'
%
%   Output est (also results/<id>/estimation.mat)
%     .id, .title, .cfg, .opts   scenario and merged options
%     .key, .data_key   hashes of the estimation problem and of its data
%     .params     table: name, kind, prior, prior_mean, prior_q05, prior_q95 (the
%                 prior inside the bounds), lower, upper, start, mode, mode_sd, and
%                 with chains mean, median, sd, q05, q95, rhat, ess
%     .par        the parameters as hetlearn.estimation.problem describes them
%     .sample     [first, last]; .loglik_start; .n_obs
%     .mode       .x, .log_posterior, .log_likelihood, .log_prior, .searches (table),
%                 .check (hetlearn.estimation.maximize)
%     .hessian    hetlearn.estimation.hessian
%     .marginal   log marginal likelihood: .laplace, .harmonic_mean (mean over the
%                 shares in .shares, .by_share, .largest_weight)
%     .chains     [] or .draws (draws x chains x parameters, after the burn-in),
%                 .value, .acceptance, .scale, .n_burn, .seed, .highest (.x, .value:
%                 the draw with the highest log posterior, burn-in included)
%     .densities  table: name, x, prior, posterior (for figures)
%     .likelihood table by quarter at the mode: date, llt, n_obs, error of each
%                 observable
%     .events     events of the projection facility at the mode
%     .meta       times, number of evaluations, IRIS version
%   Files: estimation.mat, estimates.csv, estimation_loglik.csv,
%   estimation_densities.csv, estimation.txt (summary), and the folder estimation/
%   with the pieces.
%
%   Steps. (1) hetlearn.estimation.problem. (2) estimation.mode.starts searches for
%   the posterior mode (hetlearn.estimation.maximize): the first from the start
%   values, the others from prior draws; the best is the mode. (3) The Hessian
%   there. When it is not positive definite the point is no proper maximum or the
%   data and the priors leave a direction open: this is reported, there is no
%   Laplace approximation, and asking for chains is an error. With learning the mode
%   often lies next to a jump of the likelihood, where the projection facility starts
%   or stops acting in a quarter: the Hessian then describes the side of the mode, and
%   there is no Laplace approximation either. (4) With
%   estimation.sampler.draws > 0 the chains (hetlearn.estimation.metropolis), from
%   points spread around the mode, their convergence statistics and the modified
%   harmonic mean. A draw above the mode means that the searches missed the
%   maximum: a warning (hetlearn:estimate:higher_draw) gives the difference, and
%   est.chains.highest.x is the place to start the next search from.
%
%   The call computes on one thread (maxNumCompThreads), because the matrices are
%   small and several threads slow each other down. To use more processor cores run
%   the pieces in several MATLAB sessions.
%
%   The scenario at the estimates: hetlearn.at_estimates. Several models on the
%   same data: hetlearn.compare_estimates. Figures: hetlearn.plot_estimates.
%
%   See also hetlearn.run, hetlearn.at_estimates, hetlearn.compare_estimates.

ID = 'hetlearn:estimate';
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
ip = inputParser;
ip.addParameter('save', true);
ip.addParameter('results_dir', fullfile(root, 'results'));
ip.addParameter('quiet', false);
ip.addParameter('redo', false);
ip.addParameter('part', '');
ip.addParameter('number', 1);
ip.parse(varargin{:});
a = ip.Results;
say = @(varargin) fprintf(varargin{:});
if logical(a.quiet)
    say = @(varargin) [];
end
part = char(a.part);
if ~any(strcmp(part, {'', 'search', 'hessian', 'chain'}))
    error(ID, '''part'' must be ''search'', ''hessian'' or ''chain''.');
end
if ~isempty(part) && ~logical(a.save)
    error(ID, '''part'' needs ''save'', true: the pieces are read from the results folder.');
end
tAll = tic;
started = datestr(now, 'yyyy-mm-dd HH:MM:SS'); %#ok<TNOW1,DATST>
threads = maxNumCompThreads(1);
back = onCleanup(@() maxNumCompThreads(threads));
if ~isfield(cfg, 'id') || isempty(cfg.id)
    error(ID, 'cfg.id must be set.');
end
E = hetlearn.estimation.problem(cfg);
e = E.opts.estimation;
n = numel(E.par);
folder = '';
if logical(a.save)
    folder = fullfile(a.results_dir, char(cfg.id), 'estimation');
    if logical(a.redo) && exist(folder, 'dir') == 7
        if isempty(part)
            delete(fullfile(folder, '*.mat'));
        elseif exist(piece(folder, part, a.number), 'file') == 2
            delete(piece(folder, part, a.number));
        end
    end
    if exist(folder, 'dir') ~= 7
        mkdir(folder);
    end
end
say('[hetlearn] %s: estimation of %d parameters, model %s, mode %s, %s-%s (likelihood from %s), %d observations\n', ...
    char(cfg.id), n, E.spec.name, E.opts.expectations.mode, txt(E.first), txt(E.last), txt(E.loglik_start), E.n_obs);
if ~E.rational && isempty(E.fast)
    say('  every quarter is solved by IRIS (%s)\n', E.fast_why);
end

% ---- (2) posterior mode -----------------------------------------------------------------------------------
f = @(x) target(E, x);
todo = 1:e.mode.starts;
if strcmp(part, 'search')
    if ~ismember(a.number, todo)
        error(ID, '''number'' must be between 1 and estimation.mode.starts = %d.', e.mode.starts);
    end
    todo = a.number;
end
for k = todo
    [x0, note] = start_point(E, k, e.mode.seed);
    if k == 1 && exist(piece(folder, 'search', 1), 'file') ~= 2
        flat_parameters(E, x0);
    end
    if any(strcmp(part, {'hessian', 'chain'}))
        need(folder, 'search', k);
    end
    say('  search %d of %d, from %s\n', k, e.mode.starts, note);
    s = hetlearn.estimation.maximize(f, x0, E.lower, E.upper, E.scale, 'max_iter', e.mode.max_iter, 'tol', e.mode.tol, ...
        'print', ~logical(a.quiet), 'file', piece(folder, 'search', k), 'key', sprintf('%s|%s', E.key, num2text(x0)));
    say('  search %d: log posterior %.4f, %s (%d iterations, %d evaluations, %.0f s)\n', k, s.value, s.reason, ...
        s.iterations, s.n_eval, s.runtime_s);
    R(k) = s; %#ok<AGROW>
end
if strcmp(part, 'search')
    est = [];
    return
end
[~, best] = max([R.value]);
x = R(best).x;
[x, vm] = to_bounds(E, x, R(best).value);

% ---- (3) Hessian ----------------------------------------------------------------------------------------------
key = sprintf('%s|%s', E.key, num2text(x));
file = piece(folder, 'hessian');
hs = read_piece(file, key);
if isempty(hs)
    if strcmp(part, 'chain')
        error(ID, 'No Hessian yet: run hetlearn.estimate(cfg, ''part'', ''hessian'') before the chains.');
    end
    t = tic;
    hs = hetlearn.estimation.hessian(f, x, E.lower, E.upper, E.scale);
    hs.runtime_s = toc(t);
    write_piece(file, key, hs);
end
say('  Hessian at the mode: %s (%d evaluations, %.0f s)\n', hessian_text(hs, E.names), hs.n_eval, hs.runtime_s);
if strcmp(part, 'hessian')
    est = [];
    return
end

% ---- (4) chains -----------------------------------------------------------------------------------------------------
sp = e.sampler;
C = struct([]);
if strcmp(part, 'chain') && sp.draws == 0
    error(ID, 'estimation.sampler.draws is 0: there are no chains to run.');
end
if sp.draws > 0
    if ~hs.positive_definite
        error(ID, ['The Hessian at the posterior mode is not positive definite (%s), so the chains have no covariance ' ...
            'matrix for their proposals. Look at the parameters it names: their priors, their bounds, or whether the ' ...
            'data can tell them apart. Mode and Hessian are in %s.'], hessian_text(hs, E.names), folder);
    end
    todo = 1:sp.chains;
    if strcmp(part, 'chain')
        if ~ismember(a.number, todo)
            error(ID, '''number'' must be between 1 and estimation.sampler.chains = %d.', sp.chains);
        end
        todo = a.number;
    end
    S = proposal_covariance(hs, E.scale);
    ck = sprintf('%s|%d %.17g %.17g %d', key, sp.draws, sp.burn, sp.acceptance, sp.seed);
    for k = todo
        x1 = spread_start(E, x, S, k, sp.seed);
        c = hetlearn.estimation.metropolis(@(y) hetlearn.estimation.posterior(E, y), x1, E.lower, E.upper, S, ...
            'draws', sp.draws, 'burn', sp.burn, 'acceptance', sp.acceptance, 'seed', sp.seed, 'chain', k, ...
            'file', piece(folder, 'chain', k), 'key', ck, 'print', ~logical(a.quiet));
        say('  chain %d of %d: %d draws, acceptance rate %.2f, %.0f s\n', k, sp.chains, sp.draws, c.acceptance, ...
            c.runtime_s);
        if isempty(C)
            C = c;
        else
            C(k) = c;
        end
    end
    if strcmp(part, 'chain')
        est = [];
        return
    end
end

% ---- results ---------------------------------------------------------------------------------------------------------
est = assemble(cfg, E, x, vm, R, best, hs, C);
if ~isempty(est.chains) && est.chains.highest.value > est.mode.log_posterior + 0.01
    warning('hetlearn:estimate:higher_draw', ['%s: a draw of the chains has a log posterior %.3f above the mode, so the ' ...
        'searches missed the maximum. Start again from est.chains.highest.x or with more searches.'], est.id, ...
        est.chains.highest.value - est.mode.log_posterior);
end
est.meta = struct('started', started, 'finished', datestr(now, 'yyyy-mm-dd HH:MM:SS'), 'runtime_s', toc(tAll), ... %#ok<TNOW1,DATST>
    'runtime_search_s', sum([R.runtime_s]), 'runtime_hessian_s', hs.runtime_s, 'runtime_chains_s', 0, ...
    'n_eval', sum([R.n_eval]) + hs.n_eval, 'iris_version', char(string(iris.version())), ...
    'model_folder', E.spec.folder, 'model_hash', E.info.model_hash, 'database', E.spec.database);
if ~isempty(C)
    est.meta.runtime_chains_s = sum([C.runtime_s]);
    est.meta.n_eval = est.meta.n_eval + sum([C.n_eval]);
end
est.summary = summary_text(est);
if logical(a.save)
    write_results(est, fileparts(folder));
end
if ~logical(a.quiet)
    fprintf('%s\n', est.summary);
    if logical(a.save)
        fprintf('  saved %s\n', fileparts(folder));
    end
end
end


% =========================================================================
function [v, sig] = target(E, x)
[v, ~, ~, out] = hetlearn.estimation.posterior(E, x);
sig = out.signature;
end


function [x0, note] = start_point(E, k, seed)
% search 1: the start values; the others: the first prior draw with a likelihood
if k == 1
    x0 = E.start;
    note = 'the start values';
    [v, ~, ~, out] = hetlearn.estimation.posterior(E, x0);
    if ~isfinite(v)
        more = '';
        if ~isempty(out.error)
            more = [': ' out.error.message];
        end
        error('hetlearn:estimate', 'No likelihood at the start values: %s%s', out.reason, more);
    end
    return
end
rs = RandStream('mlfg6331_64', 'Seed', seed);
rs.Substream = k;
for r = 1:500
    x0 = zeros(numel(E.par), 1);
    for i = 1:numel(E.par)
        p = E.par(i);
        u = hetlearn.estimation.prior('cdf', p.prior, [p.lower, p.upper]);
        x0(i) = hetlearn.estimation.prior('quantile', p.prior, u(1) + (u(2) - u(1))*rand(rs));
    end
    if all(x0 > E.lower & x0 < E.upper) && isfinite(hetlearn.estimation.posterior(E, x0))
        note = sprintf('prior draw %d with a likelihood', r);
        return
    end
end
error('hetlearn:estimate', 'None of 500 prior draws has a likelihood: the priors allow almost no stable model.');
end


function flat_parameters(E, x0)
% a parameter that does not enter the likelihood is most likely a mistake in the table
[~, l0] = hetlearn.estimation.posterior(E, x0);
flat = false(1, numel(x0));
for i = 1:numel(x0)
    d = 0.05*min([E.scale(i), x0(i) - E.lower(i), E.upper(i) - x0(i)]);
    x = x0;
    x(i) = x0(i) + d;
    [~, l] = hetlearn.estimation.posterior(E, x);
    flat(i) = abs(l - l0) < 1e-9;
end
if any(flat)
    warning('hetlearn:estimate:flat', ['The likelihood does not change with %s at the start values: the posterior of such ' ...
        'a parameter is its prior.'], strjoin(E.names(flat), ', '));
end
end


function [x, v] = to_bounds(E, x, v)
% the search approaches a bound without reaching it: move there if the density is defined and not lower
for i = find(min(x - E.lower, E.upper - x) < 1e-3*E.scale)'
    y = x;
    if x(i) - E.lower(i) < E.upper(i) - x(i)
        y(i) = E.lower(i);
    else
        y(i) = E.upper(i);
    end
    w = hetlearn.estimation.posterior(E, y);
    if w >= v
        x = y;
        v = w;
    end
end
end


function S = proposal_covariance(hs, scale)
% inverse Hessian; for a parameter whose mode is at a bound, where the density falls like exp(-slope*distance),
% the variance of that exponential distribution
b = hs.at_bound;
S = hs.covariance;
S(b, :) = 0;
S(:, b) = 0;
i = find(b);
S(sub2ind(size(S), i, i)) = min(1./hs.slope(b), scale(b)).^2;
end


function x1 = spread_start(E, x, S, k, seed)
% start of chain k: a draw around the mode with twice the standard deviations of the approximation
rs = RandStream('mlfg6331_64', 'Seed', seed);
rs.Substream = 1000 + k;
L = chol(S, 'lower');
c = 2;
for r = 1:200
    x1 = x + c*(L*randn(rs, numel(x), 1));
    if all(x1 > E.lower & x1 < E.upper) && isfinite(hetlearn.estimation.posterior(E, x1))
        return
    end
    if mod(r, 20) == 0
        c = c/1.5;
    end
end
error('hetlearn:estimate', 'No start for chain %d: no point around the mode has a likelihood.', k);
end


% =========================================================================
function est = assemble(cfg, E, x, vm, R, best, hs, C)
n = numel(E.par);
[lp, ll, lpr, out] = hetlearn.estimation.posterior(E, x);
if abs(lp - vm) > 1e-6*max(1, abs(vm))
    error('hetlearn:estimate', 'The log posterior at the mode is %.8f, the search had %.8f.', lp, vm);
end
est = struct();
est.id = char(cfg.id);
est.title = '';
if isfield(cfg, 'title')
    est.title = char(cfg.title);
end
est.cfg = cfg;
est.opts = E.opts;
est.key = E.key;
est.data_key = E.data_key;
est.par = E.par;
est.sample = [E.first, E.last];
est.loglik_start = E.loglik_start;
est.n_obs = E.n_obs;
pr = zeros(n, 3);
for i = 1:n
    p = E.par(i);
    u = hetlearn.estimation.prior('cdf', p.prior, [p.lower, p.upper]);
    pr(i, :) = [hetlearn.estimation.prior('mean', p.prior, p.lower, p.upper), ...
        hetlearn.estimation.prior('quantile', p.prior, u(1) + (u(2) - u(1))*[0.05 0.95])];
end
T = table({E.par.name}', {E.par.kind}', arrayfun(@(p) hetlearn.estimation.prior('text', p.prior), E.par', ...
    'UniformOutput', false), pr(:, 1), pr(:, 2), pr(:, 3), E.lower, E.upper, E.start, x, hs.sd, ...
    'VariableNames', {'name', 'kind', 'prior', 'prior_mean', 'prior_q05', 'prior_q95', 'lower', 'upper', 'start', 'mode', 'mode_sd'});
est.mode = struct('x', x, 'log_posterior', lp, 'log_likelihood', ll, 'log_prior', lpr, 'searches', [], 'best', best, ...
    'converged', R(best).converged, 'reason', R(best).reason, 'check', R(best).check);
nS = numel(R);
far = NaN(nS, 1);
for k = 1:nS
    far(k) = max(abs(R(k).x - x)./scale_of(hs.sd, E.scale));
end
est.mode.searches = table((1:nS)', arrayfun(@(r) r.trace(1, 1), R'), [R.value]', [R.converged]', far, [R.iterations]', ...
    [R.n_eval]', [R.runtime_s]', {R.reason}', 'VariableNames', {'search', 'after_first_iteration', 'log_posterior', ...
    'converged', 'largest_distance_sd', 'iterations', 'evaluations', 'runtime_s', 'end'});
est.mode.x_by_search = [R.x];
est.hessian = hs;
H = hs.matrix;
if any(hs.at_jump)
    H(:) = NaN;                            % the density is not close to normal on every side of the mode
end
est.marginal = struct('laplace', hetlearn.estimation.marginal_likelihood('laplace', lp, H), 'harmonic_mean', NaN, ...
    'shares', [], 'by_share', [], 'largest_weight', []);
est.chains = [];
X = [];
if ~isempty(C)
    nb = C(1).n_burn;
    nd = size(C(1).draws, 1) - nb;
    m = numel(C);
    D = zeros(nd, m, n);
    V = zeros(nd, m);
    for k = 1:m
        D(:, k, :) = reshape(C(k).draws(nb+1:end, :), nd, 1, n);
        V(:, k) = C(k).value(nb+1:end);
    end
    dg = hetlearn.estimation.diagnostics(D);
    X = reshape(D, nd*m, n);
    q = sorted_quantiles(X, [0.5 0.05 0.95]);
    T.mean = mean(X, 1)';
    T.median = q(1, :)';
    T.sd = std(X, 0, 1)';
    T.q05 = q(2, :)';
    T.q95 = q(3, :)';
    T.rhat = dg.rhat;
    T.ess = dg.ess;
    est.chains = struct('draws', D, 'value', V, 'acceptance', [C.acceptance], 'scale', [C.scale], 'n_burn', nb, ...
        'n_draws', nb + nd, 'seed', E.opts.estimation.sampler.seed, 'highest', highest_draw(C));
    sh = 0.1:0.1:0.9;
    [v, w] = hetlearn.estimation.marginal_likelihood('harmonic_mean', X, V(:), E.lower, E.upper, sh);
    est.marginal.harmonic_mean = mean(v);
    est.marginal.shares = sh;
    est.marginal.by_share = v;
    est.marginal.largest_weight = w;
end
est.params = T;
est.densities = hetlearn.estimation.densities(E.par, x, hs.sd, X);
L = table(hetlearn.util.date_str(E.dates)', out.llt', sum(isfinite(E.Y), 1)', 'VariableNames', {'date', 'llt', 'n_obs'});
for i = 1:numel(E.observables)
    L.(['error_' E.observables{i}]) = out.err(i, :)';
end
est.likelihood = L;
ev = out.events;
est.events = table(cell(0, 1), cell(0, 1), cell(0, 1), cell(0, 1), 'VariableNames', {'date', 'type', 'variable', 'detail'});
for k = 1:numel(ev)
    est.events(k, :) = {hetlearn.util.date_str(ev(k).date), {ev(k).type}, {ev(k).variable}, {ev(k).detail}};
end
end


function h = highest_draw(C)
h = struct('x', [], 'value', -Inf);
for k = 1:numel(C)
    [v, i] = max(C(k).value);
    if v > h.value
        h = struct('x', C(k).draws(i, :)', 'value', v);
    end
end
end


function s = scale_of(sd, scale)
s = sd;
s(~isfinite(s)) = scale(~isfinite(s));
end


function q = sorted_quantiles(X, p)
S = sort(X, 1);
N = size(S, 1);
q = zeros(numel(p), size(S, 2));
for i = 1:numel(p)
    r = min(max(p(i)*N + 0.5, 1), N);
    a = floor(r);
    b = min(a + 1, N);
    q(i, :) = S(a, :) + (r - a)*(S(b, :) - S(a, :));
end
end


function s = hessian_text(hs, names)
if hs.positive_definite
    s = 'positive definite';
elseif isnan(hs.smallest_eigenvalue)
    s = 'not positive definite: a derivative could not be computed';
else
    d = hs.direction;
    [~, k] = sort(abs(d), 'descend');
    k = k(abs(d(k)) > 0.2);
    k = k(1:min(4, numel(k)));
    s = sprintf('not positive definite: smallest scaled eigenvalue %.2g along %s', hs.smallest_eigenvalue, ...
        strjoin(arrayfun(@(i) sprintf('%s (%+.2f)', names{i}, d(i)), k', 'UniformOutput', false), ', '));
end
b = find(hs.at_bound)';
if ~isempty(b)
    s = sprintf('%s; mode at a bound: %s', s, strjoin(names(b), ', '));
end
if any(hs.at_jump)
    s = [s '; the likelihood jumps next to the mode'];
    if any(hs.center ~= hs.x)
        s = [s ', the second derivatives are taken beside it'];
    end
end
if ~isempty(hs.jumps)
    c = cellfun(@(t) strjoin(names(sscanf(strrep(t, ',', ' '), '%d')), ' and '), hs.jumps, 'UniformOutput', false);
    s = sprintf('%s; derivatives across a jump, not reliable: %s', s, strjoin(c, '; '));
end
end


% =========================================================================
function s = summary_text(est)
T = est.params;
L = {};
L{end+1} = sprintf('%s: estimation of %s, expectations.mode = ''%s''', est.id, est.opts.model, est.opts.expectations.mode);
L{end+1} = sprintf('sample %s-%s, likelihood from %s, %d observations', txt(est.sample(1)), txt(est.sample(2)), ...
    txt(est.loglik_start), est.n_obs);
L{end+1} = sprintf('log posterior at the mode %.4f = log likelihood %.4f + log prior %.4f', est.mode.log_posterior, ...
    est.mode.log_likelihood, est.mode.log_prior);
L{end+1} = sprintf('search: %s', est.mode.reason);
if height(est.mode.searches) > 1
    s = est.mode.searches;
    L{end+1} = sprintf('%d searches: log posterior %s; largest distance from the mode in standard deviations %s', height(s), ...
        strjoin(compose('%.3f', s.log_posterior), ', '), strjoin(compose('%.2g', s.largest_distance_sd), ', '));
end
L{end+1} = sprintf('Hessian: %s', hessian_text(est.hessian, T.name));
if ~isfinite(est.marginal.laplace)
    L{end+1} = 'log marginal likelihood: no Laplace approximation (see the Hessian)';
else
    L{end+1} = sprintf('log marginal likelihood: %.3f (Laplace approximation)', est.marginal.laplace);
end
if ~isempty(est.chains)
    v = est.marginal.by_share;
    if isfinite(est.marginal.harmonic_mean)
        L{end+1} = sprintf('log marginal likelihood: %.3f (modified harmonic mean, %.3f to %.3f over the shares %g to %g)', ...
            est.marginal.harmonic_mean, min(v), max(v), est.marginal.shares(1), est.marginal.shares(end));
    else
        L{end+1} = 'log marginal likelihood: no modified harmonic mean (too few different draws)';
    end
    L{end+1} = sprintf('%d chains of %d draws, %d discarded; acceptance rates %s; largest R-hat %.3f (%s), smallest effective sample size %.0f (%s)', ...
        size(est.chains.draws, 2), est.chains.n_draws, est.chains.n_burn, strjoin(compose('%.2f', est.chains.acceptance), ', '), ...
        max(T.rhat), T.name{find(T.rhat == max(T.rhat), 1)}, min(T.ess), T.name{find(T.ess == min(T.ess), 1)});
end
if ~isempty(est.chains) && est.chains.highest.value > est.mode.log_posterior + 0.01
    L{end+1} = sprintf('WARNING: a draw of the chains has a log posterior %.3f above the mode (est.chains.highest)', ...
        est.chains.highest.value - est.mode.log_posterior);
end
if height(est.events) > 0
    L{end+1} = sprintf('the projection facility acts %d times at the mode (est.events)', height(est.events));
end
L{end+1} = '';
w = max(cellfun(@numel, T.name)) + 2;
if isempty(est.chains)
    L{end+1} = sprintf('%-*s %10s %10s   %s', w, 'parameter', 'mode', 'sd', 'prior');
    for i = 1:height(T)
        L{end+1} = sprintf('%-*s %10.4g %10.4g   %s', w, T.name{i}, T.mode(i), T.mode_sd(i), T.prior{i}); %#ok<AGROW>
    end
else
    L{end+1} = sprintf('%-*s %10s %10s %10s %10s %7s %7s   %s', w, 'parameter', 'mode', 'mean', '5%', '95%', 'R-hat', 'ESS', ...
        'prior');
    for i = 1:height(T)
        L{end+1} = sprintf('%-*s %10.4g %10.4g %10.4g %10.4g %7.3f %7.0f   %s', w, T.name{i}, T.mode(i), T.mean(i), ...
            T.q05(i), T.q95(i), T.rhat(i), T.ess(i), T.prior{i}); %#ok<AGROW>
    end
end
near = close_to_prior(est);
if ~isempty(near)
    L{end+1} = '';
    L{end+1} = sprintf('posterior close to the prior (90 percent interval more than 0.9 times as wide): %s', strjoin(near, ', '));
end
s = strjoin(L, newline);
end


function c = close_to_prior(est)
% parameters about which the data say little
T = est.params;
w = 2*sqrt(2)*erfinv(0.9)*T.mode_sd;       % of a normal density with the standard deviation at the mode
if ~isempty(est.chains)
    w = T.q95 - T.q05;
end
c = T.name(w > 0.9*(T.prior_q95 - T.prior_q05))';
end


function write_results(est, out)
hetlearn.util.save_mat(fullfile(out, 'estimation.mat'), struct('est', est));
writetable(est.params, fullfile(out, 'estimates.csv'), 'QuoteStrings', true);
writetable(est.likelihood, fullfile(out, 'estimation_loglik.csv'));
writetable(est.densities, fullfile(out, 'estimation_densities.csv'));
fid = fopen(fullfile(out, 'estimation.txt'), 'w', 'n', 'UTF-8');
fprintf(fid, '%s\n', est.summary);
fclose(fid);
end


% =========================================================================
function f = piece(folder, what, k)
if isempty(folder)
    f = '';
elseif strcmp(what, 'hessian')
    f = fullfile(folder, [what '.mat']);
else
    f = fullfile(folder, sprintf('%s_%d.mat', what, k));
end
end


function need(folder, what, k)
f = piece(folder, what, k);
if exist(f, 'file') ~= 2
    error('hetlearn:estimate', '%s is missing: run hetlearn.estimate(cfg, ''part'', ''%s'', ''number'', %d) first.', f, what, k);
end
end


function v = read_piece(file, key)
v = [];
if ~isempty(file) && exist(file, 'file') == 2
    L = load(file);
    if strcmp(L.key, key)
        v = L.v;
    end
end
end


function write_piece(file, key, v)
if ~isempty(file)
    s = struct('key', key);
    s.v = v;
    hetlearn.util.save_mat(file, s);
end
end


function s = num2text(x)
s = sprintf('%.17g ', x);
end


function s = txt(d)
s = char(dat2str(d));
end
