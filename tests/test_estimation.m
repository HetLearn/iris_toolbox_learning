function R = test_estimation(part)
%TEST_ESTIMATION  hetlearn.estimate and the package hetlearn.estimation (user guide section 8).
%
%   R = test_estimation()             every check
%   R = test_estimation('tools')      E1-E7: priors, bounds, optimizer, Hessian, marginal likelihood, sampler
%   R = test_estimation('toy')        E8-E12: likelihoods of the toy NK model, errors
%   R = test_estimation('estimate')   E13-E17: hetlearn.estimate and what uses its output, toy NK model
%   R = test_estimation('packages')   E18-E20: published posterior (as07), likelihoods with learning (ijcb3, sw07)
%   Each part takes about one minute.
%
%   Tools
%   E1  prior densities: values computed by hand from the formulas of the distributions, integral 1, mean and
%       standard deviation by quadrature, distribution function = integral of the density, quantile = its inverse
%   E2  bounds: value(free(x)) = x, slope = numerical derivative
%   E3  optimizer: a quadratic with bounds, a curved ridge; a function without a value in part of the space
%   E4  optimizer at a jump: the maximum next to an oblique jump is found up to 0.1 (known in closed form); a
%       better region behind a jump is reached; an interrupted search continues to the same point, a finished one
%       goes on with a smaller tolerance
%   E5  Hessian: exact for a quadratic; a saddle is reported with its direction; a maximum at a bound is reported
%       with its slope; a direction without information is reported; at the edge of a jump, and where two jumps
%       meet, the derivatives are those of the smooth side; a jump is reported when it is closer than a tenth of a
%       standard deviation
%   E6  marginal likelihood: Laplace approximation = closed form for a normal posterior, modified harmonic mean
%       within 0.05, also with bounds
%   E7  sampler: moments of a correlated normal distribution, acceptance rate, same draws after an interruption,
%       independent streams; R-hat and effective sample size of independent and of autocorrelated draws, R-hat of
%       chains with different means and with different spreads
%       a state file that another program holds for a moment is written when it is free
%   Likelihoods, toy NK model
%   E8  rational expectations: log likelihood = IRIS loglik = the general Kalman history, at random parameter values
%   E9  learning: log likelihood at random parameter values and gains = a fresh hetlearn.run with
%       history.mode = 'kalman', for two agent types, three agent types, an estimated forecast multiplier, a
%       weight on past values that is zero at the start values, and initial beliefs from a learning equilibrium
%       and from the presample
%   E10 fast solver: the same ALM as IRIS at random beliefs, stable or not; new places of the beliefs are noticed
%   E11 a parameter vector without a stable solution, or outside the bounds, has log likelihood -Inf and a reason
%   E12 mistakes in the options are errors that name the parameter or option
%   hetlearn.estimate, toy NK model
%   E13 the whole call: files, tables, and the log likelihood of every quarter at the mode = hetlearn.run at the
%       estimates, also when the sample starts later than the filter range of the package; the summary names a
%       parameter about which the data say nothing; a warning names an option that the run does not read
%   E14 pieces: 'search', 'hessian' and 'chain' in separate calls give the same result as one call; finished pieces
%       are not computed again, 'redo' with 'part' repeats that piece only
%   E15 at_estimates: from the output, the id and the csv file (its path, or its path in the package folder); errors
%       for another model and for a missing file, a warning when the estimation had a data file of its own
%   E16 compare_estimates: differences, probabilities, other data are an error; plot_estimates writes a figure
%   E17 the option block estimation does not change hetlearn.run
%   Model packages
%   E18 as07: log posterior density = the one stored by Herbst and Schorfheide (2016) at each of their 250 draws,
%       log likelihood at the published values
%   E19 as07: the search from the published values ends at the mode stored by the authors
%   E20 ijcb3 and sw07 with switching: log likelihood = hetlearn.run with history.mode = 'kalman'

if nargin < 1 || isempty(part)
    part = 'all';
end
R = struct('name', {}, 'pass', {}, 'msg', {});
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, 'scenarios'));          % the test master_options
if any(strcmp(part, {'all', 'tools'}))
    R = tools(R, here);
end
if any(strcmp(part, {'all', 'toy'}))
    R = toy_likelihoods(R, here);
end
if any(strcmp(part, {'all', 'estimate'}))
    R = toy_estimates(R, here);
end
if any(strcmp(part, {'all', 'packages'}))
    R = packages(R, here);
end
end


% =====================================================================================================
function R = tools(R, here)
P = @(varargin) hetlearn.estimation.prior(varargin{:});

% ---- E1: priors -------------------------------------------------------------------------------------
nm = 'estimation E1: prior densities by hand: normal, gamma, beta, inverse gamma, uniform';
try
    % gamma, mean 2 and sd 0.5: k = 16, theta = 1/8; beta, mean 0.5 and sd 0.2: a = b = 2.625;
    % inverse gamma, s0 = 0.4 and nu = 4: s = 0.64
    v = [P('logpdf', P('new', 'normal', 0.4, 0.2), 0.7), -0.5*log(2*pi) - log(0.2) - 0.5*1.5^2
         P('logpdf', P('new', 'gamma', 2, 0.5), 2.3), 16*log(8) + 15*log(2.3) - 8*2.3 - sum(log(1:15))
         P('logpdf', P('new', 'beta', 0.5, 0.2), 0.3), 1.625*log(0.3*0.7) - 2*gammaln(2.625) + gammaln(5.25)
         P('logpdf', P('new', 'inv_gamma_scale', 0.4, 4), 0.25), log(2) + 2*log(0.32) - 5*log(0.25) - 0.32/0.25^2
         P('logpdf', P('new', 'uniform', -1, 3), 0.5), -log(4)];
    d = max(abs(v(:, 1) - v(:, 2)));
    R = add(R, nm, d < 1e-12, sprintf('largest difference %.2g', d));
catch err
    R = add(R, nm, false, err.message);
end
nm = 'estimation E1: prior densities integrate to one and have the mean and standard deviation asked for';
try
    T = {'normal', -0.3, 0.7; 'gamma', 1.5, 0.25; 'gamma', 0.5, 0.5; 'beta', 0.25, 0.1; 'beta', 0.7, 0.2; ...
        'inv_gamma', 0.5, 0.3; 'inv_gamma', 0.1, 2; 'inv_gamma_scale', 0.5, 4; 'inv_gamma_scale', 1, 8; 'uniform', 0.2, 1.4};
    e = zeros(size(T, 1), 5);
    for i = 1:size(T, 1)
        p = P('new', T{i, :});
        % substitution x = quantile(u): the integrals run over (0, 1) and test density and quantile together
        g = @(h) integral(@(z) h(z).*exp(P('logpdf', p, z)), P('quantile', p, 1e-13), P('quantile', p, 0.5), ...
            'RelTol', 1e-11, 'AbsTol', 1e-14) + integral(@(t) h(exp(t)).*exp(P('logpdf', p, exp(t)) + t), ...
            log(max(P('quantile', p, 0.5), 1e-300)), top(p), 'RelTol', 1e-11, 'AbsTol', 1e-14);
        if strcmp(T{i, 1}, 'normal')
            g = @(h) integral(@(z) h(z).*exp(P('logpdf', p, z)), p.a - 12*p.b, p.a + 12*p.b, 'RelTol', 1e-11, 'AbsTol', 1e-14);
        end
        e(i, 1) = abs(g(@(z) ones(size(z))) - 1);
        e(i, 2) = abs(g(@(z) z) - p.mean)/p.sd;
        if isfinite(p.sd) && p.sd < 1.5            % the second moment of inv_gamma(0.1, 2) converges too slowly
            e(i, 3) = abs(sqrt(g(@(z) (z - p.mean).^2)) - p.sd)/p.sd;
        end
        x = P('quantile', p, [0.01 0.3 0.5 0.9 0.999]);
        e(i, 4) = max(abs(P('cdf', p, x) - [0.01 0.3 0.5 0.9 0.999]));
        lo = max(p.lower, P('quantile', p, 1e-13));
        e(i, 5) = abs(integral(@(z) exp(P('logpdf', p, z)), lo, x(4), 'RelTol', 1e-11, 'AbsTol', 1e-14, 'Waypoints', x(1:3)) - 0.9);
    end
    d = max(e, [], 1);
    R = add(R, nm, d(1) < 1e-8 && d(2) < 1e-4 && d(3) < 2e-3 && d(4) < 1e-10 && d(5) < 1e-8, ...
        sprintf('integral %.2g, mean %.2g, sd %.2g, cdf(quantile) %.2g, cdf = integral %.2g', d));
catch err
    R = add(R, nm, false, err.message);
end
nm = 'estimation E1: mean of a prior between bounds = quadrature; without bounds = the mean asked for';
try
    T = {'normal', 1.5, 0.25, 1, Inf; 'normal', -0.3, 0.7, -Inf, 0.1; 'gamma', 1.5, 0.25, 1, Inf; 'gamma', 0.5, 0.4, 0.2, 0.9; ...
        'beta', 0.5, 0.2, 0.1, 0.7; 'inv_gamma', 0.5, 0.3, 0.2, 2; 'inv_gamma_scale', 0.5, 4, 0.3, 1; 'uniform', 0.2, 1.4, 0.5, 2};
    e = zeros(size(T, 1), 2);
    for i = 1:size(T, 1)
        p = P('new', T{i, 1:3});
        r = P('quantile', p, P('cdf', p, [T{i, 4:5}])*(1 - 2e-13) + 1e-13);     % finite ends
        g = @(h) integral(@(z) h(z).*exp(P('logpdf', p, z)), r(1), r(2), 'RelTol', 1e-12, 'AbsTol', 1e-15);
        e(i, 1) = abs(P('mean', p, T{i, 4:5}) - g(@(z) z)/g(@(z) ones(size(z))));
        e(i, 2) = abs(P('mean', p, p.lower, p.upper) - p.mean);
    end
    R = add(R, nm, max(e(:, 1)) < 1e-8 && max(e(:, 2)) < 1e-12, sprintf('largest differences %.2g, %.2g', max(e)));
catch err
    R = add(R, nm, false, err.message);
end
nm = 'estimation E1: inverse gamma with an infinite standard deviation; density -Inf outside the support';
try
    p = P('new', 'inv_gamma', 0.1, Inf);
    m = integral(@(t) exp(2*t + P('logpdf', p, exp(t))), -12, 12, 'RelTol', 1e-10);
    a = [P('logpdf', p, [-1 0]), P('logpdf', P('new', 'beta', 0.5, 0.2), [-0.1 1.1]), P('logpdf', P('new', 'uniform', 0, 1), [-0.1 1.1])];
    R = add(R, nm, abs(m - 0.1) < 1e-5 && all(a == -Inf), sprintf('mean %.6f (0.1)', m));
catch err
    R = add(R, nm, false, err.message);
end
for c = {{'cauchy', 0, 1}, 'one of'; {'beta', 0.5, 0.6}, 'variance'; {'gamma', -1, 1}, 'positive'; {'normal', 0, 0}, 'positive'; ...
        {'uniform', 1, 1}, 'below'; {'gamma', 1, Inf}, 'finite'; {'normal', [], 1}, 'numbers'}'
    R = expect_error(R, sprintf('estimation E1: bad prior %s rejected', c{1}{1}), 'hetlearn:estimation:prior', c{2}, ...
        @() P('new', c{1}{:}));
end

% ---- E2: bounds -------------------------------------------------------------------------------------
nm = 'estimation E2: bounded values and unbounded coordinates: inverse maps, slope = derivative';
try
    lo = [-Inf; 0; -Inf; 0.2; -3];
    hi = [Inf; Inf; 1; 1.7; 5];
    x = [0.7; 2.1; -4; 0.9; 4.9];
    B = @(c, v) hetlearn.estimation.bounds(c, v, lo, hi);
    u = B('free', x);
    d1 = max(abs(B('value', u) - x));
    num = zeros(5, 1);
    for i = 1:5
        h = zeros(5, 1);
        h(i) = 1e-6;
        y = (B('value', u + h) - B('value', u - h))/2e-6;
        num(i) = y(i);
    end
    d2 = max(abs(num - B('slope', u)));
    y = B('value', [0; -800; -800; 800; -800]);
    R = add(R, nm, d1 < 1e-14 && d2 < 1e-8 && all(y >= lo & y <= hi), sprintf('inverse %.2g, slope %.2g', d1, d2));
catch err
    R = add(R, nm, false, err.message);
end

% ---- E3: optimizer ------------------------------------------------------------------------------------
M = @(varargin) hetlearn.estimation.maximize(varargin{:});
nm = 'estimation E3: optimizer: correlated quadratic, one parameter pushed to its bound';
try
    A = [4 1.2 0.3; 1.2 1 0.2; 0.3 0.2 0.5];
    c = [0.3; 1.4; 2];                             % the second coordinate is bounded by 1
    f = @(x) deal(-0.5*(x - c)'*A*(x - c), '');
    r = M(f, [0.1; 0.5; 0.5], [-Inf; 0; 0], [Inf; 1; Inf], [1; 0.3; 1], 'tol', 1e-9);
    k = [1 3];
    y = c;
    y(2) = 1;
    y(k) = c(k) - A(k, k)\A(k, 2)*(1 - c(2));      % maximum with the second coordinate at 1
    d = abs(r.x - y);
    R = add(R, nm, r.converged && max(d(k)) < 1e-3 && d(2) < 1e-3, sprintf('distance %s, %d evaluations, %s', ...
        strjoin(compose('%.2g', d'), ' '), r.n_eval, r.reason));
catch err
    R = add(R, nm, false, err.message);
end
nm = 'estimation E3: optimizer: curved ridge (Rosenbrock) and a region without values';
try
    f = @(x) deal(-(100*(x(2) - x(1)^2)^2 + (1 - x(1))^2), '');
    r1 = M(f, [-1.2; 1], [-Inf; -Inf], [Inf; Inf], [1; 1], 'tol', 1e-10, 'max_iter', 500);
    r2 = M(@(x) holes(x), [2.5; 2.5], [-Inf; -Inf], [Inf; Inf], [1; 1], 'tol', 1e-10);
    R = add(R, nm, r1.converged && max(abs(r1.x - 1)) < 1e-3 && r2.converged && max(abs(r2.x - [1; 1.2])) < 1e-4, ...
        sprintf('ridge: distance %.2g, %d iterations; region without values: distance %.2g', max(abs(r1.x - 1)), r1.iterations, ...
        max(abs(r2.x - [1; 1.2]))));
catch err
    R = add(R, nm, false, err.message);
end
R = expect_error(R, 'estimation E3: optimizer: no value at the start point is an error', 'hetlearn:estimation:maximize', ...
    'start point', @() M(@(x) deal(-Inf, ''), 0, -1, 1, 1));

% ---- E4: optimizer and jumps --------------------------------------------------------------------------
nm = 'estimation E4: optimizer: maximum next to an oblique jump, 6 parameters, found up to 0.1';
try
    n = 6;
    w = [3 2 2 1 1 0.5]'/norm([3 2 2 1 1 0.5]);
    A = diag([1 2 0.5 1 4 1]) + 0.3;
    c = (1:n)'/10;
    b = w'*c - 1;                                  % the maximum lies one unit behind the jump, where f is 50 lower
    f = @(x) wall(x, A, c, w, b, 50);
    r = M(f, c - 3*w, -Inf(n, 1), Inf(n, 1), ones(n, 1));
    best = -0.5/(w'*(A\w));                        % maximum of the quadratic on the plane w'x = b
    R = add(R, nm, r.value <= best + 1e-9 && r.value > best - 0.1, sprintf('%.4f, maximum %.4f, %d evaluations', r.value, best, r.n_eval));
catch err
    R = add(R, nm, false, err.message);
end
nm = 'estimation E4: optimizer: a better region behind a jump is reached';
try
    f = @(x) wall(x, A, c, w, b, 0.1);             % now only 0.1 lower: the maximum itself is the best point
    r = M(f, c - 3*w, -Inf(n, 1), Inf(n, 1), ones(n, 1), 'tol', 1e-9);
    R = add(R, nm, r.converged && max(abs(r.x - c)) < 1e-3, sprintf('distance %.2g, %d evaluations', max(abs(r.x - c)), r.n_eval));
catch err
    R = add(R, nm, false, err.message);
end
nm = 'estimation E4: optimizer: an interrupted search continues to the same point as an uninterrupted one';
try
    file = [tempname '.mat'];
    f = @(x) deal(-(10*(x(2) - x(1)^2)^2 + (1 - x(1))^2), '');
    a = {[-1.2; 1], [-Inf; -Inf], [Inf; Inf], [1; 1], 'tol', 1e-10};
    r1 = M(f, a{:});
    r2 = M(f, a{:}, 'max_iter', 4, 'file', file, 'key', 'k');
    r3 = M(f, a{:}, 'file', file, 'key', 'k');
    r4 = M(f, a{:}, 'file', file, 'key', 'k');     % finished: nothing to do
    delete(file);
    b = [a(1:end-1), {0.1}];
    r5 = M(f, b{:}, 'file', file, 'key', 'k');
    r6 = M(f, a{:}, 'file', file, 'key', 'k');     % a smaller tolerance: goes on
    r7 = M(f, b{:}, 'file', file, 'key', 'k');     % a larger one: nothing to do
    delete(file);
    R = add(R, nm, ~r2.converged && isequal(r3.x, r1.x) && r3.n_eval == r1.n_eval && isequal(r4.x, r1.x) && r4.n_eval == r1.n_eval && ...
        r5.converged && r6.n_eval > r5.n_eval && r6.value > -1e-9 && isequal(r7.x, r6.x) && r7.n_eval == r6.n_eval, ...
        sprintf('%d iterations, interrupted after %d; tolerance 0.1: %.2g below the maximum, then 1e-10: %.2g', r1.iterations, ...
        r2.iterations, -r5.value, -r6.value));
catch err
    R = add(R, nm, false, err.message);
end

% ---- E5: Hessian ----------------------------------------------------------------------------------------
Hs = @(varargin) hetlearn.estimation.hessian(varargin{:});
nm = 'estimation E5: Hessian of a quadratic is exact, with very different scales';
try
    D = diag([1e-3 1 50]);
    A = D*[1 0.6 0.2; 0.6 1 -0.3; 0.2 -0.3 1]*D;
    r = Hs(@(x) deal(-0.5*x'*(A*x), ''), zeros(3, 1), -Inf(3, 1), Inf(3, 1), [300; 2; 0.1]);
    d = max(max(abs(r.matrix - A)./sqrt(diag(A)*diag(A)')));
    dc = max(max(abs(r.covariance*A - eye(3))));
    R = add(R, nm, r.positive_definite && d < 1e-6 && dc < 1e-2 && isempty(r.jumps), sprintf('relative difference %.2g', d));
catch err
    R = add(R, nm, false, err.message);
end
nm = 'estimation E5: Hessian: a saddle and a direction without information are not positive definite, direction named';
try
    A = [1 1.5 0; 1.5 1 0; 0 0 1];                 % negative along (1, -1, 0)
    r1 = Hs(@(x) deal(-0.5*x'*(A*x), ''), zeros(3, 1), -Inf(3, 1), Inf(3, 1), ones(3, 1));
    r2 = Hs(@(x) deal(-0.5*(x(1) + x(2))^2 - 0.5*x(3)^2, ''), zeros(3, 1), -Inf(3, 1), Inf(3, 1), ones(3, 1));
    q = @(r) abs(abs(r.direction(1:2)) - 1) < 1e-3 & r.direction(1:2)*-1 ~= r.direction([2 1])*-1;
    R = add(R, nm, ~r1.positive_definite && r1.smallest_eigenvalue < -0.4 && ~r2.positive_definite && all(isnan(r1.sd)) && ...
        all(q(r1)) && all(q(r2)) && abs(r1.direction(3)) < 1e-3, sprintf('smallest scaled eigenvalues %.3g and %.2g', ...
        r1.smallest_eigenvalue, r2.smallest_eigenvalue));
catch err
    R = add(R, nm, false, err.message);
end
nm = 'estimation E5: Hessian: maximum at a bound: slope there, curvature of the others; derivatives next to a jump';
try
    f = @(x) deal(2*x(1) - 0.5*(x(2) - 1)^2*4 - 0.3*x(1)*(x(2) - 1), '');
    r1 = Hs(f, [1; 1], [0; -Inf], [1; Inf], [0.3; 1]);
    g = @(x) jump_near(x);                         % jumps at a distance of 0.02 from the maximum
    r2 = Hs(g, [0; 0], [-Inf; -Inf], [Inf; Inf], [1; 1]);
    R = add(R, nm, isequal(r1.at_bound, [true; false]) && abs(r1.slope(1) - 2) < 1e-6 && abs(r1.sd(2) - 0.5) < 1e-6 && isnan(r1.sd(1)) ...
        && r1.positive_definite && max(max(abs(r2.matrix - [1 0.5; 0.5 1]))) < 1e-6, ...
        sprintf('slope %.4f, sd %.4f; next to a jump %.2g', r1.slope(1), r1.sd(2), max(max(abs(r2.matrix - [1 0.5; 0.5 1])))));
catch err
    R = add(R, nm, false, err.message);
end

nm = 'estimation E5: Hessian: maximum at the edge of a jump and where two jumps meet: derivatives of the smooth side';
try
    A = [2 0.6 -0.4; 0.6 1 0.3; -0.4 0.3 1.5];
    q = {[1; -0.5; 2], [1 1; 1 -1; 0.5 0.5]};      % the second pair of jumps leaves x(2) no side without one
    d = zeros(1, 2);
    ok = true;
    for k = 1:2
        r = Hs(@(x) edge(x, A, q{k}), zeros(3, 1), -Inf(3, 1), Inf(3, 1), ones(3, 1));
        d(k) = max(max(abs(r.matrix - A)));
        ok = ok && r.positive_definite && all(r.at_jump) && isempty(r.jumps) && any(r.center ~= 0) && norm(r.center) < 0.1 && r.value == 0;
    end
    r = Hs(@(x) edge(x, A, zeros(3, 1)), zeros(3, 1), -Inf(3, 1), Inf(3, 1), ones(3, 1));
    ok = ok && ~any(r.at_jump) && isequal(r.center, zeros(3, 1));
    R = add(R, nm, ok && max(d) < 1e-6, sprintf('largest differences %.2g and %.2g', d));
catch err
    R = add(R, nm, false, err.message);
end
nm = 'estimation E5: Hessian: jumps on both sides: reported when one is closer than a tenth of a standard deviation';
try
    f = @(a, b) @(x) deal(-0.5*x^2 - 3*(x < a || x > b), sprintf('%d', x < a || x > b));
    r1 = Hs(f(-0.15, 0.08), 0, -Inf, Inf, 1);
    r2 = Hs(f(-0.2, 0.2), 0, -Inf, Inf, 3);        % the first step crosses both, a tenth of the standard deviation none
    r3 = Hs(f(-0.4, 0.3), 0, -Inf, Inf, 1);
    d = abs([r1.matrix r2.matrix r3.matrix] - 1);
    R = add(R, nm, isequal([r1.at_jump r2.at_jump r3.at_jump], [true false false]) && max(d) < 1e-9 && ...
        isequal([r1.center r2.center r3.center], [0 0 0]), sprintf('largest difference %.2g', max(d)));
catch err
    R = add(R, nm, false, err.message);
end

% ---- E6: marginal likelihood -------------------------------------------------------------------------------
nm = 'estimation E6: marginal likelihood of a normal posterior: Laplace exact, modified harmonic mean within 0.05';
try
    n = 5;
    s = RandStream('mlfg6331_64', 'Seed', 11);
    L = [1 0 0 0 0; 0.5 1 0 0 0; -0.3 0.2 1 0 0; 0.1 0.4 -0.2 1 0; 0 0 0.6 0.3 1]*diag([1 0.5 2 0.1 1]);
    S = L*L';
    k = -7.3;                                      % log marginal likelihood: density = exp(k) times a normal density
    X = (L*randn(s, n, 40000))';
    lp = k - n/2*log(2*pi) - 0.5*log(det(S)) - 0.5*sum((X/L').^2, 2);
    v1 = hetlearn.estimation.marginal_likelihood('laplace', k - n/2*log(2*pi) - 0.5*log(det(S)), inv(S));
    v2 = hetlearn.estimation.marginal_likelihood('harmonic_mean', X, lp, -Inf(n, 1), Inf(n, 1));
    v3 = hetlearn.estimation.marginal_likelihood('laplace', 0, [1 2; 2 1]);
    R = add(R, nm, abs(v1 - k) < 1e-10 && max(abs(v2 - k)) < 0.05 && isnan(v3), sprintf('%.6f, %.3f to %.3f (%.1f)', v1, min(v2), max(v2), k));
catch err
    R = add(R, nm, false, err.message);
end
nm = 'estimation E6: modified harmonic mean with bounds: gamma, beta and uniform posteriors with known constants';
try
    s = RandStream('mlfg6331_64', 'Seed', 12);
    q = {P('new', 'gamma', 1, 0.6), P('new', 'beta', 0.7, 0.2), P('new', 'uniform', -1, 2)};
    X = zeros(40000, 3);
    lp = 4.2*ones(40000, 1);
    for i = 1:3
        X(:, i) = P('quantile', q{i}, rand(s, 40000, 1));
        lp = lp + P('logpdf', q{i}, X(:, i));
    end
    v = hetlearn.estimation.marginal_likelihood('harmonic_mean', X, lp, [0; 0; -1], [Inf; 1; 2]);
    R = add(R, nm, max(abs(v - 4.2)) < 0.05, sprintf('%.3f to %.3f (4.2)', min(v), max(v)));
catch err
    R = add(R, nm, false, err.message);
end

% ---- E7: sampler ------------------------------------------------------------------------------------------------
nm = 'estimation E7: sampler: moments of a truncated and correlated normal distribution, acceptance rate near the target';
try
    S = [1 0.7; 0.7 1];
    f = @(x) -0.5*x'*(S\x);
    a = {[0.2; 0.1], [-Inf; 0], [Inf; Inf], eye(2), 'draws', 30000, 'burn', 0.2, 'acceptance', 0.35, 'seed', 5};
    D = zeros(24000, 4, 2);
    acc = zeros(1, 4);
    for k = 1:4
        c = hetlearn.estimation.metropolis(f, a{:}, 'chain', k);
        D(:, k, :) = reshape(c.draws(c.n_burn+1:end, :), [], 1, 2);
        acc(k) = c.acceptance;
    end
    m = [0.7 1]*sqrt(2/pi);                        % the second is truncated at 0: half-normal, the first follows it
    X = reshape(D, [], 2);
    dg = hetlearn.estimation.diagnostics(D);
    e = abs(mean(X) - m)./(std(X)./sqrt(dg.ess'));
    R = add(R, nm, all(e < 4) && all(dg.rhat < 1.01) && all(abs(acc - 0.35) < 0.06) && abs(std(X(:, 2)) - sqrt(1 - 2/pi)) < 0.03, ...
        sprintf('means %.3f %.3f (%.3f %.3f), acceptance %s, effective sizes %.0f %.0f', mean(X), m, ...
        strjoin(compose('%.2f', acc), ' '), dg.ess));
catch err
    R = add(R, nm, false, err.message);
end
nm = 'estimation E7: sampler: interrupted and uninterrupted chains have the same draws; other chain, other draws';
try
    file = [tempname '.mat'];
    a = {[0; 0.1], [-Inf; 0], [Inf; Inf], eye(2), 'draws', 600, 'seed', 7, 'chain', 2};
    c1 = hetlearn.estimation.metropolis(f, a{:});
    stopping('reset', 340);
    try
        hetlearn.estimation.metropolis(@(x) stopping(f, x), a{:}, 'file', file, 'key', 'k', 'every', 0);
    catch err
        assert(strcmp(err.identifier, 'test:stop'), err.message);
    end
    L = load(file);
    c2 = hetlearn.estimation.metropolis(f, a{:}, 'file', file, 'key', 'k');
    c3 = hetlearn.estimation.metropolis(f, a{1:end-1}, 3);
    delete(file);
    R = add(R, nm, isequal(c1.draws, c2.draws) && isequal(c1.value, c2.value) && L.st.k > 0 && L.st.k < 600 && ~isequal(c1.draws, c3.draws), ...
        sprintf('continued after draw %d', L.st.k));
catch err
    R = add(R, nm, false, err.message);
end
nm = 'estimation E7: a file that another program holds for a moment is written when it is free';
f = [tempname '.mat'];
hetlearn.util.save_mat(f, struct('st', 1));
h = java.io.RandomAccessFile(f, 'rw');         % keeps the file open, so that it cannot be replaced
clock_ = timer('StartDelay', 1.5, 'TimerFcn', @(varargin) h.close());
start(clock_);
t0 = tic;
hetlearn.util.save_mat(f, struct('st', 2));
L = load(f);
R = add(R, nm, L.st == 2 && exist([f '.tmp'], 'file') ~= 2, sprintf('written after %.1f s', toc(t0)));
delete(clock_);
delete(f);

nm = 'estimation E7: R-hat and effective sample size: independent draws, autocorrelation 0.9, chains with other means or spreads';
try
    s = RandStream('mlfg6331_64', 'Seed', 21);
    x = randn(s, 20000, 4);
    y = filter(sqrt(1 - 0.81), [1 -0.9], x);
    z = x;
    z(:, 1) = z(:, 1) + 1;
    dg = hetlearn.estimation.diagnostics(cat(3, x, y, z, x.*[1 1 3 3]));
    want = 80000*(1 - 0.9)/(1 + 0.9);
    R = add(R, nm, abs(dg.ess(1)/80000 - 1) < 0.1 && abs(dg.ess(2)/want - 1) < 0.15 && dg.rhat(1) < 1.001 && dg.rhat(2) < 1.01 && ...
        all(dg.rhat(3:4) > 1.05), sprintf('sizes %.0f (80000), %.0f (%.0f); R-hat %.4f %.4f %.3f %.3f', dg.ess(1), dg.ess(2), want, dg.rhat));
catch err
    R = add(R, nm, false, err.message);
end
end


function t = top(p)
% upper end of the integral over log(x)
if isfinite(p.upper)
    t = log(p.upper);
else
    t = log(hetlearn.estimation.prior('quantile', p, 0.5)) + 14;
end
end


function [v, s] = holes(x)
% a normal density without a value in part of the plane
s = '';
v = -0.5*(x(1) - 1)^2 - 0.5*(x(2) - 1.2)^2;
if x(1) + x(2) > 5.2 || x(1) < 0.3
    v = -Inf;
end
end


function [v, s] = wall(x, A, c, w, b, drop)
v = -0.5*(x - c)'*A*(x - c);
s = '';
if w'*x > b
    v = v - drop;
    s = 'behind';
end
end


function [v, s] = jump_near(x)
v = -0.5*(x(1)^2 + x(1)*x(2) + x(2)^2);
s = '';
if x(1) > 0.02
    v = v - 1;
    s = 'behind';
end
end


function [v, s] = edge(x, A, B)
% a density that rises toward zero, its maximum, where every column b of B gives a jump: 3 lower where b'*x > 0
over = B'*x > 1e-12;
v = sum(B, 2)'*x - 0.5*x'*A*x - 3*any(over);
s = sprintf('%d', over);
end


function v = stopping(f, x)
% a function that fails after a number of calls
persistent n
if ischar(f)
    n = x;
    return
end
n = n - 1;
if n < 0
    error('test:stop', 'stopped');
end
v = f(x);
end


% =====================================================================================================
function R = toy_likelihoods(R, here)
s = RandStream('mlfg6331_64', 'Seed', 3);

% ---- E8: rational expectations -------------------------------------------------------------------------
nm = 'estimation E8: rational expectations: log likelihood = IRIS loglik, 6 random parameter vectors (< 1e-7)';
try
    c = toy_cfg(here, 'rational');
    E = hetlearn.estimation.problem(c);
    d = zeros(1, 6);
    db = hetlearn.load_database(E.spec);
    for k = 1:6
        x = near_start(E, s, 0.5);
        ll = hetlearn.estimation.likelihood(E, x);
        o = hetlearn.estimation.apply(E.opts, E.par, x);
        m = hetlearn.load_model(E.spec, o);
        db2 = databank.clip(db, E.first, E.last);
        [~, llt] = iris_loglik(m, db2, E.first, E.last);
        d(k) = abs(ll - sum(llt(E.G.nPre+1:end)));
    end
    R = add(R, nm, max(d) < 1e-7, sprintf('largest difference %.2g, log likelihood %.4f', max(d), ll));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end

% ---- E9: learning ----------------------------------------------------------------------------------------
V = {'switching', 'two agent types', []; 'learning', 'learners only', []; 'types', 'three agent types', []; ...
    'multiplier', 'a forecast multiplier that is estimated', []; 'backward', 'a weight on past values, zero at the start', []; ...
    'equilibrium', 'initial beliefs that reproduce themselves', []; 'presample', 'initial beliefs from the presample', []};
for q = 1:size(V, 1)
    nm = sprintf('estimation E9: %s: log likelihood = hetlearn.run with the Kalman history at 3 random vectors (< 1e-7)', V{q, 2});
    try
        c = toy_cfg(here, V{q, 1});
        E = hetlearn.estimation.problem(c);
        d = zeros(1, 3);
        ne = 0;
        for k = 1:3
            x = near_start(E, s, 0.6);
            [ll, out] = hetlearn.estimation.likelihood(E, x);
            assert(isempty(out.reason), out.reason);
            d(k) = abs(ll - run_loglik(c, E, x));
            ne = ne + numel(out.events);
        end
        R = add(R, nm, max(d) < 1e-7, sprintf('largest difference %.2g, log likelihood %.4f, %d events of the projection facility', ...
            max(d), ll, ne));
    catch err
        R = add(R, nm, false, getReport(err, 'basic'));
    end
end

% ---- E10: fast solver ------------------------------------------------------------------------------------------
nm = 'estimation E10: fast solver: ALM at random beliefs and shares = IRIS (< 1e-9), unstable points recognized';
try
    c = toy_cfg(here, 'switching');
    E = hetlearn.estimation.problem(c);
    assert(~isempty(E.fast), 'no fast solver: %s', E.fast_why);
    m = E.m;
    d = 0;
    count = [0 0 0];
    for k = 1:200
        P = struct('alpha_pie', randn(s), 'beta_pie', 3*rand(s) - 1.3, 'n1_pie', rand(s), 'n2_pie', NaN);
        P.n2_pie = 1 - P.n1_pie;
        [ss, ok] = hetlearn.engine.fast_solver('solve', E.fast, cellfun(@(q) P.(q), reshape(E.fast.names, [], 1)));
        w = warning('off', 'all');
        m1 = assign(m, P);
        [m1, okI] = hetlearn.engine.solve_model(m1, E.spec);
        warning(w);
        if ok ~= okI
            count(3) = count(3) + 1;               % must not happen
        elseif ok
            count(1) = count(1) + 1;
            d = max(d, same_space(ss, m1));
        else
            count(2) = count(2) + 1;
        end
    end
    R = add(R, nm, d < 1e-9 && count(1) > 20 && count(2) > 10 && count(3) == 0, ...
        sprintf('%d stable, %d unstable, %d disagree; largest difference %.2g', count, d));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end

nm = 'estimation E10: fast solver: beliefs or shares at new places of the model are noticed; set up again it equals IRIS (< 1e-9)';
try
    c = toy_cfg(here, 'backward');
    E = hetlearn.estimation.problem(c);
    x = E.start;
    [~, ok0] = hetlearn.engine.fast_solver('values', E.fast, E.m);
    x(end) = 0.1;                                  % the past value now enters with a weight that depends on the shares
    m = hetlearn.load_model(E.spec, hetlearn.estimation.apply(E.opts, E.par, x), 'base', E.info);
    [~, ok1] = hetlearn.engine.fast_solver('values', E.fast, m);
    [F, why] = hetlearn.engine.fast_solver('setup', m, E.fast.names);
    assert(~isempty(F), why);
    P = struct('alpha_pie__BR', 0.1, 'beta_pie__BR', 0.4, 'n_RE_pie', 0.3, 'n_BR_pie', 0.7);
    [ss, ok2] = hetlearn.engine.fast_solver('solve', F, cellfun(@(q) P.(q), reshape(F.names, [], 1)));
    d = same_space(ss, hetlearn.engine.solve_model(assign(m, P), E.spec));
    R = add(R, nm, ok0 && ~ok1 && ok2 && d < 1e-9, sprintf('largest difference %.2g', d));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end

% ---- E11: no likelihood ----------------------------------------------------------------------------------------
nm = 'estimation E11: outside the bounds and without a stable solution: log posterior -Inf with a reason';
try
    c = toy_cfg(here, 'rational');
    c.estimation.params{2, 5} = 0;                 % lower bound of phi_pi
    E = hetlearn.estimation.problem(c);
    x = E.start;
    x(2) = 0.1;                                    % the policy rate reacts too little to inflation
    [lp, ll, lpr, out] = hetlearn.estimation.posterior(E, x);
    y = E.start;
    y(1) = -1;                                     % kap has a gamma prior
    [lp2, ~, ~, out2] = hetlearn.estimation.posterior(E, y);
    R = add(R, nm, lp == -Inf && ll == -Inf && isfinite(lpr) && contains(out.reason, 'stable') && lp2 == -Inf && ...
        contains(out2.reason, 'bounds'), sprintf('"%s", "%s"', out.reason, out2.reason));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end

% ---- E12: mistakes -----------------------------------------------------------------------------------------------
P = 'hetlearn:estimation:params';
O = 'hetlearn:estimation:problem';
B = @(varargin) hetlearn.estimation.problem(changed(toy_cfg(here, 'switching'), varargin{:}));
L = {
    'unknown parameter',               P, 'kapp',            @() B('row', {'kapp', 'gamma', 0.05, 0.02, [], [], []})
    'parameter of the toolbox',        P, 'n1_pie',          @() B('row', {'n1_pie', 'beta', 0.5, 0.1, [], [], []})
    'two rows for one parameter',      P, 'two rows',        @() B('row', {'kap', 'gamma', 0.05, 0.02, [], [], []})
    'prior that does not exist',       P, 'one of',          @() B('row', {'phi_y', 'cauchy', 0.05, 0.02, [], [], []})
    'bounds outside the support',      P, 'leave no values', @() B('row', {'phi_y', 'gamma', 0.1, 0.05, -2, -1, []})
    'start value outside the bounds',  P, 'start value',     @() B('row', {'phi_y', 'gamma', 0.1, 0.05, 0, 0.2, 0.5})
    'option without a number',         P, 'no number',       @() B('row', {'gain.rule', 'gamma', 0.1, 0.05, 0, 1, []})
    'option that the run does not have', P, 'no such option', @() B('row', {'gain.by_var.pie', 'gamma', 0.1, 0.05, 0, 1, []})
    'text instead of a bound',         P, 'numbers',         @() B('row', {'phi_y', 'gamma', 0.1, 0.05, 'a', 1, []})
    'option that no path leads to',    P, 'must be a number in', @() B('row', {'forecast.horizon', 'gamma', 8, 2, [], [], []})
    'bounds that the option rejects',  P, 'does not take',   @() B('row', {'gain.a', 'gamma', 0.1, 0.05, [], [], []}, 'rows', 1)
    'no parameters',                   O, 'Nothing to estimate', @() B('rows', 0)
    'presample without a likelihood',  O, 'leaves no quarter',   @() B('presample', 200)
    'presample too short',             O, 'shorter than',        @() B('presample', 0)
    'presample too short for its regressions', O, 'too short for', @() B('init', 'presample', 'presample', 2)
    'learning without the history',    O, 'history.learn',       @() B('learn', false)
    'initial beliefs from a smoothed history', O, 'training_ols', @() B('init', 'training_ols')
    'another start of learning',       O, 'beliefs.init.date',   @() B('date', qq(2010, 1))
    'quarter without data',            O, 'No observable has data', @() B('sample', [qq(1999, 1), qq(2029, 4)])};
for i = 1:size(L, 1)
    if strcmp(L{i, 1}, 'bounds that the option rejects')
        L{i, 4} = @() B('row', {'gain.value', 'gamma', 0.1, 0.05, [], [], []}, 'drop', 'gain.value');
    end
    R = expect_error(R, ['estimation E12: ' L{i, 1} ' is an error'], L{i, 2}, L{i, 3}, L{i, 4});
end
R = expect_error(R, 'estimation E12: a learning option with rational expectations is an error', P, 'no effect', ...
    @() hetlearn.estimation.problem(changed(toy_cfg(here, 'rational'), 'row', {'gain.value', 'gamma', 0.05, 0.02, 0, 1, []})));
R = expect_error(R, 'estimation E12: unknown field in param_values is an error', 'hetlearn:load_model:params', 'kapp', ...
    @() hetlearn.run(changed(toy_cfg(here, 'rational'), 'value', 'kapp'), 'save', false, 'quiet', true));
end


% =====================================================================================================
function R = toy_estimates(R, here)
dir0 = tempname;
mkdir(dir0);
back = onCleanup(@() rmdir(dir0, 's'));
E = @(varargin) hetlearn.estimate(varargin{:}, 'results_dir', dir0, 'quiet', true);

% ---- E13: the whole call ----------------------------------------------------------------------------------
c = toy_cfg(here, 'switching');
c.estimation.sample = [qq(2000, 1), qq(2012, 4)];
c.estimation.params = c.estimation.params([1 4 5], :);             % kap, std_e_u, gain.value
c.estimation.sampler = struct('draws', 120, 'chains', 2, 'seed', 4);
c.id = 'toy_switching';
e1 = [];
nm = 'estimation E13: hetlearn.estimate: files, tables, mode better than the start, Hessian, chains';
try
    e1 = E(c);
    f = fullfile(dir0, 'toy_switching');
    has = cellfun(@(x) exist(fullfile(f, x), 'file') == 2, {'estimation.mat', 'estimates.csv', 'estimation_loglik.csv', ...
        'estimation_densities.csv', 'estimation.txt', 'estimation/search_1.mat', 'estimation/hessian.mat', 'estimation/chain_2.mat'});
    p0 = hetlearn.estimation.posterior(hetlearn.estimation.problem(c), e1.params.start);
    T = e1.params;
    ok = all(has) && e1.mode.log_posterior > p0 && e1.mode.converged && e1.hessian.positive_definite && height(T) == 3 && ...
        isequal(size(e1.chains.draws), [60 2 3]) && all(T.q05 < T.mean & T.mean < T.q95) && all(T.mode_sd > 0) && ...
        height(e1.densities) == 600 && e1.chains.highest.value <= e1.mode.log_posterior + 0.01 && abs(sum(e1.likelihood.llt(e1.likelihood.n_obs > 0 & (1:height(e1.likelihood))' > 4)) - ...
        e1.mode.log_likelihood) < 1e-8 && isfinite(e1.marginal.laplace) && isfinite(e1.marginal.harmonic_mean);
    R = add(R, nm, ok, sprintf('log posterior %.3f (start %.3f), Laplace %.2f, harmonic mean %.2f', e1.mode.log_posterior, p0, ...
        e1.marginal.laplace, e1.marginal.harmonic_mean));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end
nm = 'estimation E13: log likelihood by quarter at the mode = hetlearn.run at the estimates, forecast stage included (< 1e-7)';
try
    k = c;
    k.id = 'toy_run';
    k.history.mode = 'kalman';
    k.forecast.origin = e1.sample(2);
    r = hetlearn.run(hetlearn.at_estimates(k, e1), 'save', false, 'quiet', true);
    d = max(abs(r.kalman.loglik - e1.mode.log_likelihood), max(abs(r.kalman.llt(:) - e1.likelihood.llt(:))));
    R = add(R, nm, d < 1e-7, sprintf('largest difference %.2g', d));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end
nm = 'estimation E13: the same for a sample that starts later than the filter range, estimates from the csv file (< 1e-7)';
try
    k.estimation.sample = [qq(2003, 1), qq(2012, 4)];
    k.estimation.presample = 6;
    P = hetlearn.estimation.problem(k);
    a = hetlearn.at_estimates(k, fullfile(dir0, 'toy_switching', 'estimates.csv'));
    r = hetlearn.run(a, 'save', false, 'quiet', true);
    d = abs(r.kalman.loglik - hetlearn.estimation.likelihood(P, e1.params.mode));
    R = add(R, nm, d < 1e-7 && abs(double(r.kalman.dates(1)) - double(P.first)) < 1e-6 && ...
        abs(double(r.dates.init_date) - double(P.loglik_start)) < 1e-6, sprintf('difference %.2g', d));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end
R = expect_error(R, 'estimation E13: history.start before the data is an error', 'hetlearn:re_filter:start', ...
    'history.start', @() hetlearn.run(early(k), 'save', false, 'quiet', true));

nm = 'estimation E13: a search that missed the maximum: the chain finds a higher log posterior, with a warning';
try
    k = toy_cfg(here, 'rational');
    k.id = 'toy_early';
    k.estimation.sample = c.estimation.sample;
    k.estimation.params = k.estimation.params([1 4], :);
    k.estimation.sampler = struct('draws', 200, 'chains', 1, 'seed', 2);
    E(k, 'part', 'search', 'number', 1);
    f = fullfile(dir0, 'toy_early', 'estimation', 'search_1.mat');
    L = load(f);
    P = hetlearn.estimation.problem(k);
    st = L.st;                                     % the stored search, moved half a unit away from its maximum
    st.z = st.z + 0.5;
    x = hetlearn.estimation.bounds('value', st.u0 + st.w.*st.z, P.lower, P.upper);
    st.v = hetlearn.estimation.posterior(P, x);
    save(f, 'st');
    lastwarn('', '');
    w = warning('off', 'hetlearn:estimate:higher_draw');
    e0 = E(k);
    warning(w);
    [~, id] = lastwarn();
    h = e0.chains.highest;
    v = hetlearn.estimation.posterior(P, h.x);
    R = add(R, nm, strcmp(id, 'hetlearn:estimate:higher_draw') && max(abs(e0.mode.x - x)) < 1e-10 && h.value > e0.mode.log_posterior + 0.01 && ...
        abs(v - h.value) < 1e-9 && contains(e0.summary, 'WARNING: a draw'), sprintf('%.3f above the end of the search', ...
        h.value - e0.mode.log_posterior));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end

nm = 'estimation E13: the summary names a parameter about which the data say nothing, and no other';
try
    k = toy_cfg(here, 'rational');
    k.id = 'toy_tight';
    k.estimation.sample = c.estimation.sample;
    k.estimation.params = [k.estimation.params(4, :); {'phi_y', 'normal', 0.125, 1e-4, [], [], []}];
    e0 = E(k);
    t = regexp(e0.summary, 'close to the prior [^:]*: ([^\n]*)', 'tokens', 'once');
    R = add(R, nm, isequal(t, {'phi_y'}), strjoin(t, ''));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end

nm = 'estimation E13: a warning names an option that the run does not read, and no other';
try
    k = toy_cfg(here, 'switching');
    k.estimation.sample = c.estimation.sample;
    k.estimation.mode.max_iter = 1;
    V = {'gain.value',         struct('beliefs', struct('update', 'kf')),                 'beliefs.kf.rho', 0.97
        'switching.intensity', struct('switching', struct('rule', 'bayes')),              'gain.value',     0.03
        'beliefs.kf.rho',      struct('beliefs', struct('update', 'sac')),                'gain.value',     0.03};
    ok = false(1, size(V, 1));
    said = cell(1, size(V, 1));
    for i = 1:size(V, 1)
        q = k;
        q.id = sprintf('toy_unread%d', i);
        for s = fieldnames(V{i, 2})'
            q.(s{1}) = V{i, 2}.(s{1});
        end
        q.estimation.params = [k.estimation.params(4, :); ...
            {V{i, 1}, 'uniform', 0.01, 0.99, [], [], 0.5}; {V{i, 3}, 'uniform', 0.001, 1, 0.001, 1, V{i, 4}}];
        t = regexprep(evalc('E(q, ''part'', ''search'', ''number'', 1);'), '\s+', ' ');     % the search resets lastwarn
        t = regexp(t, 'The likelihood does not change with (.*?) at the start values', 'tokens', 'once');
        said{i} = strjoin(t, '');
        ok(i) = isequal(t, V(i, 1));
    end
    R = add(R, nm, all(ok), strjoin(said, ' | '));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end

% ---- E14: pieces --------------------------------------------------------------------------------------------
nm = 'estimation E14: search, Hessian and chains in separate calls = one call; finished pieces are not computed again';
try
    k = c;
    k.id = 'toy_pieces';
    E(k, 'part', 'search', 'number', 1);
    E(k, 'part', 'hessian');
    E(k, 'part', 'chain', 'number', 2);
    E(k, 'part', 'chain', 'number', 1);
    t = tic;
    e2 = E(k);
    t2 = toc(t);
    ok = isequal(e2.mode.x, e1.mode.x) && isequal(e2.chains.draws, e1.chains.draws) && isequaln(e2.hessian.matrix, e1.hessian.matrix) && ...
        isequal(e2.marginal.harmonic_mean, e1.marginal.harmonic_mean);
    R = add(R, nm, ok && t2 < 0.5*(e1.meta.runtime_search_s + e1.meta.runtime_chains_s), ...
        sprintf('collected in %.1f s, computed in %.1f s', t2, e1.meta.runtime_search_s + e1.meta.runtime_chains_s));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end
nm = 'estimation E14: ''redo'' with ''part'' repeats that piece and keeps the others';
try
    k = c;
    k.id = 'toy_pieces';
    f = fullfile(dir0, 'toy_pieces', 'estimation', {'search_1.mat', 'hessian.mat', 'chain_1.mat', 'chain_2.mat'});
    old = 1;
    for i = 1:4
        save(f{i}, 'old', '-append');
    end
    E(k, 'part', 'chain', 'number', 2, 'redo', true);
    kept = cellfun(@(x) ~isempty(whos('-file', x, 'old')), f);
    e2 = E(k);
    R = add(R, nm, isequal(kept, [true true true false]) && isequal(e2.chains.draws, e1.chains.draws), sprintf('kept: %d %d %d %d', kept));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end
k = c;
k.id = 'toy_none';
R = expect_error(R, 'estimation E14: a chain before the search is an error', 'hetlearn:estimate', 'is missing', ...
    @() E(k, 'part', 'chain', 'number', 1));
nm = 'estimation E14: another prior starts the work again';
try
    k = c;
    k.id = 'toy_pieces';
    k.estimation.sampler.draws = 0;
    k.estimation.params{1, 4} = 1.3*k.estimation.params{1, 4};
    e3 = E(k);
    R = add(R, nm, ~strcmp(e3.key, e1.key) && strcmp(e3.data_key, e1.data_key) && ~isequal(e3.mode.x, e1.mode.x) && isempty(e3.chains), ...
        sprintf('mode moves by %.2g', max(abs(e3.mode.x - e1.mode.x))));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end

% ---- E15: at_estimates ------------------------------------------------------------------------------------------
nm = 'estimation E15: at_estimates: output, id and csv file give the same scenario; posterior mean';
try
    a = hetlearn.at_estimates(c, e1);
    b = hetlearn.at_estimates(c, 'toy_switching', 'results_dir', dir0);
    d = hetlearn.at_estimates(c, fullfile(dir0, 'toy_switching', 'estimates.csv'));
    m = hetlearn.at_estimates(c, e1, 'at', 'mean');
    v = @(q) [q.param_values.kap, q.gain.value];
    R = add(R, nm, isequal(a, b) && max(abs(v(a) - v(d))) < 1e-12 && isequal(v(a), e1.params.mode([1 3])') && ...
        isequal(v(m), e1.params.mean([1 3])'), sprintf('kap %.5f, gain %.5f', v(a)));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end
nm = 'estimation E15: at_estimates: a csv file given relative to the package folder';
f = fullfile(here, 'toy_nk', 'generated', 'test_estimates.csv');
try
    copyfile(fullfile(dir0, 'toy_switching', 'estimates.csv'), f);
    a = hetlearn.at_estimates(c, fullfile(dir0, 'toy_switching', 'estimates.csv'));
    b = hetlearn.at_estimates(c, 'generated/test_estimates.csv');
    R = add(R, nm, isequal(a, b), '');
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end
if exist(f, 'file') == 2
    delete(f);
end
R = expect_error(R, 'estimation E15: at_estimates with a file that does not exist is an error', 'hetlearn:at_estimates:none', ...
    'No file', @() hetlearn.at_estimates(c, 'generated/test_estimates.csv'));
k = c;
k.param_values.h = 0.7;
R = expect_error(R, 'estimation E15: at_estimates with other fixed parameters is an error', 'hetlearn:at_estimates:other', ...
    'param_values', @() hetlearn.at_estimates(k, e1));
nm = 'estimation E15: at_estimates: a warning when the estimation had a data file of its own';
try
    id = cell(1, 3);
    f = {'data/nk3_database.csv', 'data/other.csv'};
    w = warning('off', 'hetlearn:at_estimates:database');
    for i = 1:3
        k = c;
        k.estimation.database = f{min(i, 2)};      % the package's own file; another one; another one, from the output
        q = fullfile(dir0, 'toy_switching', 'estimates.csv');
        if i == 3
            q = e1;
            q.opts.estimation.database = f{2};
        end
        lastwarn('', '');
        hetlearn.at_estimates(k, q);
        [~, id{i}] = lastwarn();
    end
    warning(w);
    R = add(R, nm, isequal(id, {'', 'hetlearn:at_estimates:database', 'hetlearn:at_estimates:database'}), '');
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end

% ---- E16: compare_estimates, plot_estimates ------------------------------------------------------------------------
nm = 'estimation E16: compare_estimates: rational against switching on the same data';
e4 = [];
try
    k = toy_cfg(here, 'rational');
    k.id = 'toy_rational';
    k.estimation.sample = c.estimation.sample;
    k.estimation.params = k.estimation.params([1 4], :);
    e4 = E(k);
    T = hetlearn.compare_estimates({'toy_rational', 'toy_switching'}, 'results_dir', dir0);
    d = e1.marginal.laplace - e4.marginal.laplace;
    R = add(R, nm, abs(T.difference(2) - d) < 1e-10 && T.difference(1) == 0 && abs(sum(T.probability) - 1) < 1e-12 && ...
        abs(T.probability(2)/T.probability(1) - exp(d)) < 1e-8*exp(d) && isequal(T.n_params, [2; 3]), ...
        sprintf('difference %.2f, probability %.3f', d, T.probability(2)));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end
nm = 'estimation E16: compare_estimates with another sample is an error';
try
    k.id = 'toy_other';
    k.estimation.sample = [qq(2000, 1), qq(2011, 4)];
    e5 = E(k);
    R = expect_error(R, nm, 'hetlearn:compare_estimates:data', 'same data', @() hetlearn.compare_estimates({e4, e5}));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end
nm = 'estimation E16: plot_estimates writes a figure with chains and without';
try
    f1 = fullfile(dir0, 'a.png');
    f2 = fullfile(dir0, 'b.png');
    vis = get(groot, 'DefaultFigureVisible');
    set(groot, 'DefaultFigureVisible', 'off');
    h1 = hetlearn.plot_estimates(e1, 'file', f1);
    h2 = hetlearn.plot_estimates('toy_rational', 'params', {'kap'}, 'file', f2, 'results_dir', dir0);
    close([h1 h2]);
    set(groot, 'DefaultFigureVisible', vis);
    a = dir(f1);
    b = dir(f2);
    R = add(R, nm, a.bytes > 1e4 && b.bytes > 5e3, sprintf('%d and %d bytes', a.bytes, b.bytes));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end

% ---- E17: the block does not touch hetlearn.run -----------------------------------------------------------------------
nm = 'estimation E17: hetlearn.run with and without the option block estimation: same results';
try
    a = toy_cfg(here, 'switching');
    a.forecast.origin = qq(2025, 4);
    a.forecast.horizon = 8;
    b = rmfield(a, 'estimation');
    ra = hetlearn.run(a, 'save', false, 'quiet', true);
    rb = hetlearn.run(b, 'save', false, 'quiet', true);
    t = qq(2000, 1):qq(2027, 4);
    d = 0;
    for v = {'y', 'pie', 'r'}
        x = ra.paths.(v{1})(t) - rb.paths.(v{1})(t);
        d = max([d; abs(x(isfinite(x)))]);
    end
    R = add(R, nm, d == 0 && isequaln(ra.learning.pie.beta_pie(t), rb.learning.pie.beta_pie(t)), sprintf('largest difference %.2g', d));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end
end


% =====================================================================================================
function R = packages(R, here)
root = fileparts(here);
addpath(fullfile(root, 'scenarios', 'as07', 'estimation'));
hs = fullfile(root, 'models', 'as07', 'estimation', 'hs2016', 'Matfiles');
c = est_as07_re();
c.estimation.sampler.draws = 0;
E = [];

% ---- E18: the authors' draws ------------------------------------------------------------------------------
nm = 'estimation E18: as07: log posterior density = the one stored by Herbst and Schorfheide at their 250 draws (< 1e-8)';
try
    E = hetlearn.estimation.problem(c);
    D = load(fullfile(hs, 'mhdraws.mat'));
    n = size(D.Thetasim, 1);
    d = zeros(1, n);
    for i = 1:n
        d(i) = abs(hetlearn.estimation.posterior(E, D.Thetasim(i, :)') - D.logposterior(i));
    end
    R = add(R, nm, n == 250 && max(d) < 1e-8, sprintf('%d draws, largest difference %.2g', n, max(d)));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end
nm = 'estimation E18: as07: log likelihood at the published values = -315.91557171, as from the book''s code';
try
    [~, ll] = hetlearn.estimation.posterior(E, E.start);
    R = add(R, nm, abs(ll + 315.91557171) < 1e-7, sprintf('%.8f', ll));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end

% ---- E19: the authors' mode ------------------------------------------------------------------------------------
nm = 'estimation E19: as07: the search from the published means ends at the mode stored by the authors';
try
    e = hetlearn.estimate(c, 'save', false, 'quiet', true);
    M = load(fullfile(hs, 'MH_candidate.mat'), 'mode');
    d = max(abs(e.mode.x - M.mode(:))./E.scale);
    vm = hetlearn.estimation.posterior(E, min(M.mode(:), E.upper));
    R = add(R, nm, e.mode.converged && d < 2e-2 && e.mode.log_posterior > vm - 1e-3 && e.hessian.positive_definite && ...
        isequal(e.params.name(e.hessian.at_bound), {'kappa'}) && isnan(e.marginal.laplace), ...
        sprintf('largest distance %.2g prior scales; log posterior %.5f, at the stored mode %.5f; kappa at its bound', d, ...
        e.mode.log_posterior, vm));
catch err
    R = add(R, nm, false, getReport(err, 'basic'));
end

% ---- E20: learning in the model packages -----------------------------------------------------------------------------
for q = {'ijcb3', 'sw07'}
    nm = sprintf('estimation E20: %s with switching: log likelihood = hetlearn.run with the Kalman history (< 1e-6)', q{1});
    try
        if strcmp(q{1}, 'ijcb3')
            addpath(fullfile(root, 'scenarios', 'ijcb3', 'estimation'), fullfile(root, 'scenarios', 'ijcb3', 'app1_peak'));
            c = est_ijcb3_learn();
            c.estimation.sample = [qq(1960, 1), qq(2019, 4)];     % hetlearn.run starts the filter in 1960Q1
            c.estimation.presample = 4;
        else
            c = tsw07_a1_learn();                  % gain rule 'koz': the estimated number is the initial gain
            c.estimation.sample = [qq(1965, 1), qq(2019, 4)];
            c.estimation.params = {'cprobp', 'beta', 0.5, 0.1, [], [], []; 'gain.value', 'gamma', 0.05, 0.02, 0.001, 0.25, []; ...
                'std_epinf', 'inv_gamma', 0.1, 2, [], [], []};
        end
        E = hetlearn.estimation.problem(c);
        [ll, out] = hetlearn.estimation.likelihood(E, E.start);
        assert(isempty(out.reason), out.reason);
        l2 = run_loglik(c, E, E.start);
        R = add(R, nm, abs(ll - l2) < 1e-6, sprintf('%.6f, difference %.2g, %d events', ll, abs(ll - l2), numel(out.events)));
    catch err
        R = add(R, nm, false, getReport(err, 'basic'));
    end
end
end


% =====================================================================================================
function c = toy_cfg(here, what)
% the toy NK model with parameters to estimate; learning about inflation (pie)
c = struct();
c.id = ['toy_' what];
c.model = fullfile(here, 'toy_nk');
c.model_params = '';
c.expectations.mode = what;
c.expectations.variables = {'pie'};
c.gain.value = 0.03;
c.estimation.sample = [qq(2000, 1), qq(2029, 4)];
c.estimation.presample = 4;
c.estimation.params = {
    'kap',        'gamma',     0.05, 0.02, [], [], []
    'phi_pi',     'normal',    1.5,  0.25, 1.01, [], []
    'rho_u',      'beta',      0.5,  0.2,  [], [], []
    'std_e_u',    'inv_gamma', 0.5,  2,    [], [], []};
switch what
    case 'rational'
        c.expectations.variables = {'pie'};
    case 'learning'
        c.estimation.params(end+1, :) = {'gain.value', 'gamma', 0.03, 0.01, 0, 1, []};
    case 'switching'
        c.estimation.params(end+1:end+2, :) = {
            'gain.value',          'gamma', 0.03, 0.01, 0, 1,  []
            'switching.intensity', 'gamma', 2,    1,    0, [], []};
    case 'types'
        c.expectations.mode = 'switching';
        c.expectations.types = {struct('name', 'RE', 'kind', 're'), struct('name', 'BR', 'kind', 'plm'), ...
            struct('name', 'BL', 'kind', 'rule', 'rule', '0.65*x{-1} + 0.35*x{-2}')};
        c.estimation.params(end+1:end+2, :) = {
            'switching.memory', 'beta',  0.6,  0.1,  [], [], []
            'gain.value',       'gamma', 0.03, 0.01, 0,  1,  []};
    case 'multiplier'
        c.expectations.mode = 'switching';
        c.expectations.transforms = struct('kind', 'multiplier', 'types', {{'RE'}}, 'value', 0.9);
        c.estimation.params(end+1, :) = {'expectations.transforms(1).value', 'beta', 0.8, 0.1, [], [], []};
    case 'equilibrium'
        c.expectations.mode = 'switching';
        c.beliefs.init.method = 'equilibrium';
        c.estimation.params(end+1, :) = {'gain.value', 'gamma', 0.03, 0.01, 0, 1, []};
    case 'presample'
        c.expectations.mode = 'switching';
        c.beliefs.init.method = 'presample';
        c.estimation.presample = 40;
        c.estimation.params(end+1, :) = {'gain.value', 'gamma', 0.03, 0.01, 0, 1, []};
    case 'backward'
        c.expectations.mode = 'switching';
        c.expectations.transforms = struct('kind', 'myopia_anchoring', 'types', {{'RE'}}, 'value', [0.9 0]);
        c.estimation.params(end+1, :) = {'expectations.transforms(1).value(2)', 'normal', 0, 0.2, [], [], []};
end
end


function c = early(c)
c.history.start = qq(1950, 1);
end


function c = changed(c, varargin)
% a scenario with one mistake
for i = 1:2:numel(varargin)
    v = varargin{i + 1};
    switch varargin{i}
        case 'row'
            c.estimation.params(end+1, :) = v;
        case 'drop'
            c.estimation.params(strcmp(c.estimation.params(1:end-1, 1), v), :) = [];
        case 'rows'
            c.estimation.params = c.estimation.params(1:v, :);
        case 'presample'
            c.estimation.presample = v;
        case 'sample'
            c.estimation.sample = v;
        case 'learn'
            c.history.learn = v;
        case 'init'
            c.beliefs.init.method = v;
            c.beliefs.init.training_range = [qq(2000, 1), qq(2005, 4)];
        case 'date'
            c.beliefs.init.date = v;
        case 'value'
            c.param_values.(v) = 1;
    end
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
c.id = 'tmp_run';
c = hetlearn.estimation.apply(c, E.par, x);
c.compare_with = {};
c.history = struct('mode', 'kalman');
c.beliefs.init.date = E.loglik_start;
c.history_range = [];
c = rmfield(c, 'history_range');
c.forecast = struct('origin', E.last, 'horizon', 1);
r = hetlearn.run(c, 'save', false, 'quiet', true);
in = double(r.kalman.dates) >= double(E.loglik_start) - 1e-6 & double(r.kalman.dates) <= double(E.last) + 1e-6;
l = sum(r.kalman.llt(in));
end


function [l, llt] = iris_loglik(m, d, first, last)
% minus log likelihood of IRIS as log densities by quarter
o = loglik(m, d, first:last, 'relative', false, 'returnObjFuncContribs', true);
l = -sum(o(:));
llt = -reshape(o, 1, []);
end


function d = same_space(ss, m)
% largest difference between the solution matrices of the fast solver and IRIS
a = hetlearn.engine.step('build', m);
d = 0;
for f = {'T', 'R', 'K', 'Z', 'H', 'D'}
    d = max([d; abs(reshape(full(ss.(f{1})), [], 1) - reshape(full(a.(f{1})), [], 1))]);
end
end


function R = expect_error(R, name, id, needle, fun)
try
    fun();
    R = add(R, name, false, 'no error raised');
catch err
    R = add(R, name, strcmp(err.identifier, id) && contains(err.message, needle), ...
        sprintf('%s: %s', err.identifier, err.message));
end
end


function R = add(R, name, pass, msg)
R(end+1) = struct('name', name, 'pass', logical(pass), 'msg', msg);
end
