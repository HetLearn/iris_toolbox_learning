function R = test_learning_rules(part)
%TEST_LEARNING_RULES  Sample autocorrelation learning and Kalman-filter learning (user guide 4.3 and 7.4).
%
%   R = test_learning_rules()        every part
%   R = test_learning_rules(part)    'unit' | 'toy' | 'published' (or a cellstr of them)
%
%   Unit checks (no model)
%   L1   SAC with a constant gain = an independent loop of the mean, variance and autocorrelation; the
%        forecast of the PLM = a + b^2 (x - a)
%   L2   SAC with gain 1/(t+1): mean, variance and autocorrelation = sums over the sample computed from
%        scratch at every t; the difference from the moments around the full-sample mean (Hommes and Zhu
%        2014, eq. 2.6) falls like 1/t; 'sample' = those moments exactly
%   L3   SAC with a constant gain, started from the data, stays stationary: |b| <= sqrt(1 - g) in long samples of explosive,
%        trending and noisy data; from other beliefs a slope above one after one quarter, and the bound again later; the calls
%        that must fail; with a gain that changes |b| stays within the bound of the technical appendix, below one for a
%        decreasing gain, and the data that come closest to the bound push it above one when the gain rises quickly
%   L4   Kalman filter, three equations with different regressors = an independent filter in information
%        form with rho < 1; missing data
%   L5   Kalman filter with rho = 1 and sigma_v = 0 = the posterior mean and variance of a Bayesian
%        regression with a normal prior, computed from the whole sample
%   L6   Kalman filter: with a constant only and rho = 1 the gain settles at the closed form of
%        the local level model; errors = 'separate' = the equations one by one; units of measurement do not matter
%   L7   Kalman filter with sigma_v = g^2, rho = 1: with a small g close to least squares with constant
%        gain g on the same data
%   Toy New Keynesian runs (tests/toy_nk)
%   L8   beliefs.update = 'sac': recorded beliefs = an independent loop on the data of the run
%   L9   beliefs.update = 'kf': the same, two equations filtered together; also in a run in which the model has no stable
%        solution with some of the new beliefs, so that beliefs and filter go back one quarter; a regressor measured from
%        another origin (its mean is not zero) leaves the forecasts as they are
%   L10  types RE and BR spelled out = the two-type runs, 'sac' and 'kf'
%   L11  initial beliefs from a training sample, from the user and from the learning equilibrium
%   L12  projection facility: a refused update keeps the beliefs and the state of the filter
%   L13  history.mode = 'kalman' with both rules; the likelihood of hetlearn.estimate = the likelihood of the
%        run; beliefs.kf.rho as an estimated option
%   L16  runs that start from a stored state: density draws, shock decomposition, evaluation on the inversion history
%        and the continuation of a Ramsey plan = direct runs, for both rules
%   Published results
%   L14  Hommes and Zhu (2014, Journal of Economic Theory 150), Phillips curve: three learning equilibria; SAC
%        learning goes to the lower or stays at the upper one, depending on where it starts
%   L15  Hommes, Mavromatis, Ozden and Zhu (2023, Quantitative Economics 14), three-equation New Keynesian model:
%        the learning equilibrium of hetlearn.init.equilibrium for ten values of the persistence of the shocks

if nargin < 1 || isempty(part)
    part = {'unit', 'toy', 'published'};
end
part = cellstr(part);
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, 'scenarios'));
R = struct('name', {}, 'pass', {}, 'msg', {});
if any(strcmp(part, 'unit'))
    R = unit_sac(R);
    R = unit_kf(R);
end
if any(strcmp(part, 'toy'))
    R = toy(R, here);
end
if any(strcmp(part, 'published'))
    R = published(R, here);
end
end


% =========================================================================================
function R = unit_sac(R)
nm = 'rules L1: SAC with constant gain = an independent loop of mean, variance and autocorrelation';
try
    rs = RandStream('mt19937ar', 'Seed', 1);
    T = 3000;
    x = zeros(T, 1);
    for t = 2:T
        x(t) = 0.2 + 0.7*x(t-1) + 0.5*randn(rs);
    end
    d = 0;
    for g = [0.006 0.05]
        a = 0.6; b = 0.65; v = 0.4;
        phi = [a*(1 - b); b];
        M = [1 a; a a^2 + v];
        for t = 2:T
            [phi, M] = hetlearn.rls.sac(phi, M, [1; x(t-1)], x(t), g);
            e = x(t) - a;
            c = e*(x(t-1) - a);                     % covariance and variance as weighted sums
            vn = (1 - g)*v + g*e^2;
            b = ((1 - g)*b*v + b*g*e^2 + g*(c - b*e^2))/vn;
            v = vn;
            a = (1 - g)*a + g*x(t);
            d = max([d; abs(phi - [a*(1 - b); b]); abs(M(:) - [1; a; a; a^2 + v])]);
        end
    end
    q = linspace(-2, 2, 9);
    f = max(abs(phi(1) + phi(2)*(phi(1) + phi(2)*q) - (a + b^2*(q - a))));
    R = add(R, nm, d < 1e-11 && f < 1e-13, sprintf('largest difference %.2g, forecast %.2g', d, f));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L2: SAC with gain 1/(t+1) = sample moments computed from scratch; the call ''sample''';
try
    rs = RandStream('mt19937ar', 'Seed', 2);
    T = 2000;
    x = zeros(T + 1, 1);
    x(1) = 0.3;
    for t = 2:T + 1
        x(t) = 0.2 + 0.6*x(t-1) + randn(rs);
    end
    % the first observation: mean x_0, variance 0
    phi = [x(1); 0];
    M = [1 x(1); x(1) x(1)^2];
    m = cumsum(x)./(1:T+1)';                     % mean of x_0..x_t
    e = x(2:end) - m(1:end-1);
    u = x(1:end-1) - m(1:end-1);
    d = 0;
    gap = zeros(T, 1);
    for t = 1:T
        [phi, M] = hetlearn.rls.sac(phi, M, [1; x(t)], x(t+1), 1/(t + 1));
        w = x(1:t+1) - m(t+1);
        full = sum(w(1:end-1).*w(2:end))/sum(w.^2);
        gap(t) = abs(phi(2) - full);
        if any(t == [1 2 5 20 100 500 T])
            d = max([d, abs(M(1, 2) - m(t+1)), abs(M(2, 2) - M(1, 2)^2 - sum(e(1:t).^2)/(t + 1)), ...
                abs(phi(2) - sum(e(1:t).*u(1:t))/sum(e(1:t).^2))]);
        end
    end
    y = x;
    y(50) = NaN;
    [p1, M1] = hetlearn.rls.sac('sample', x);
    [p2, M2] = hetlearn.rls.sac('sample', y);
    w = x - mean(x);
    ds = max(abs([p1(2) - sum(w(1:end-1).*w(2:end))/sum(w.^2), M1(1, 2) - mean(x), M1(2, 2) - mean(x.^2), ...
        p1(1) - mean(x)*(1 - p1(2))]));
    ok = d < 1e-11 && ds < 1e-12 && all(isfinite([p2(:); M2(:)])) && max(gap(T/2:end))*T/2 < 10;
    R = add(R, nm, ok, sprintf(['recursion %.2g, sample %.2g; distance to the moments around the full-sample mean %.2g ' ...
        'after 20, %.2g after %d observations'], d, ds, gap(20), gap(T), T));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L3: SAC with a gain that changes: |b| <= its bound; below one with a decreasing gain, not with every rising one';
try
    rs = RandStream('mt19937ar', 'Seed', 33);
    kappa = @(g) (1 - g(1:end-1)).*sqrt(g(2:end)./(g(1:end-1).*(1 - g(2:end))));
    worst = -Inf;
    for r = 1:200                                          % random gains, random data
        n = 60;
        g = min(0.25, max(0.001, 0.05*exp(cumsum(0.1*randn(rs, n, 1)))));
        x = cumsum(randn(rs, n + 1, 1).*exp(randn(rs, n + 1, 1)));
        b = sac_path(x, g);
        worst = max(worst, max(abs(b(2:end)) - cummax(kappa(g))));
    end
    k = (1:40)';
    paths = {1./(k + 1), 1./(k + 20), 0.05*ones(40, 1), 0.01*1.2.^((1:16)' - 1)};
    [top, got] = deal(zeros(1, 4));
    for i = 1:4                                            % the data that make the last slope as large as possible
        g = paths{i};
        n = numel(g);
        w = g.*flipud(cumprod([1; 1 - flipud(g(2:end))]));     % weight of e_s^2 in the variance at the end
        A = diag(w(2:end).*(1 - g(1:end-1))/2, -1);            % weight of e_s*e_{s-1} in the covariance
        s = 1./sqrt(w);
        [Q, L] = eig((A + A').*(s*s'));
        [top(i), j] = max(diag(L));
        e = s.*Q(:, j);
        x = zeros(n + 1, 1);
        a = 0;
        for t = 1:n
            x(t+1) = a + e(t);
            a = a + g(t)*e(t);
        end
        b = sac_path(x, g);
        got(i) = b(end);
    end
    R = add(R, nm, worst < 1e-10 && max(abs(got - top)) < 1e-10 && all(top(1:3) < 1) && top(3) <= sqrt(0.95) && ...
        top(4) > 1 && top(4) <= max(kappa(paths{4})), sprintf(['largest |b| minus bound %.2g; largest slope that any data ' ...
        'can give: decreasing gain %.3f and %.3f, constant %.3f, gain rising by a fifth every quarter %.3f'], worst, top));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L3: SAC, |b| <= sqrt(1 - g) once the start has lost its weight; PLMs and starting values that are errors';
try
    rs = RandStream('mt19937ar', 'Seed', 3);
    worst = -Inf;
    T = 4000;
    for rho = [0 0.9 1 1.02 -1.01]
        for g = [0.02 0.1 0.3]
            x = zeros(T, 1);
            for t = 2:T
                x(t) = rho*x(t-1) + randn(rs);
            end
            x(abs(x) > 1e8) = 1e8;
            phi = [x(1); 0];
            M = [1 x(1); x(1) x(1)^2];
            for t = 2:T
                [phi, M] = hetlearn.rls.sac(phi, M, [1; x(t-1)], x(t), g);
                worst = max(worst, abs(phi(2)) - sqrt(1 - g));
            end
        end
    end
    [p, M] = hetlearn.rls.sac([0; 0.9], eye(2), [1; 5], 1, 0.2);     % mean 0, variance 1, slope 0.9; data 5 and 1
    first = p(2);                                          % 0.9 + 0.2*(1*5 - 0.9)
    late = -Inf;
    z = 1;
    for t = 1:400
        [y, z] = deal(z, 0.9*z + randn(rs));
        [p, M] = hetlearn.rls.sac(p, M, [1; y], z, 0.05);
        if t > 200
            late = max(late, abs(p(2)) - sqrt(0.95));
        end
    end
    eq = @(names, lags, c) struct('eq', struct('target', 'x', 'reg_names', {names}, 'reg_lags', lags, 'constant', c));
    hetlearn.rls.sac('check', eq({'x'}, 1, true), '');
    n = expect_id(@() hetlearn.rls.sac('check', eq({'x', 'x'}, [1 2], true), ''), 'hetlearn:rls:sacPlm') ...
        + expect_id(@() hetlearn.rls.sac('check', eq({'x'}, 1, false), ''), 'hetlearn:rls:sacPlm') ...
        + expect_id(@() hetlearn.rls.sac('check', eq({'z'}, 1, true), ''), 'hetlearn:rls:sacPlm') ...
        + expect_id(@() hetlearn.rls.sac('check', eq({'x'}, 2, true), ''), 'hetlearn:rls:sacPlm') ...
        + expect_id(@() hetlearn.rls.sac('start', [0; 1], eye(2)), 'hetlearn:rls:sacStart') ...
        + expect_id(@() hetlearn.rls.sac('sample', [1; 1; 1]), 'hetlearn:init:shortSample');
    [p, M] = hetlearn.rls.sac('start', [0.2; 0.6], [1 0.1; 0.1 0.34]);
    s = max(abs([p' - [0.2 0.6], M(1, 2) - 0.5, M(2, 2) - 0.25 - 0.33]));
    R = add(R, nm, worst < 1e-10 && abs(first - 1.72) < 1e-14 && late < 1e-3 && n == 6 && s < 1e-14, sprintf(['largest |b| - sqrt(1 - g) ' ...
        '%.2g; far from the start values %.2f after one quarter, %.2g after 200; %d of 6 errors; user values %.2g'], worst, first, ...
        late, n, s));
catch err
    R = add(R, nm, false, where(err));
end
end


function b = sac_path(x, g)
% slopes of sample autocorrelation learning on x_1, x_2, ... with the gains g; the first belief is the mean x_0
phi = [x(1); 0];
M = [1 x(1); x(1) x(1)^2];
b = zeros(numel(g), 1);
for t = 1:numel(g)
    [phi, M] = hetlearn.rls.sac(phi, M, [1; x(t)], x(t+1), g(t));
    b(t) = phi(2);
end
end


% =========================================================================================
function R = unit_kf(R)
o = struct('rho', 0.95, 'sigma_v', 0.003, 'sigma_0', 0.03, 'errors', 'joint');
nm = 'rules L4: Kalman filter on three equations together = an independent filter in information form';
try
    [Z, Y, mom, tg, phi0] = sur_data(4, 300);
    [K, R0] = hetlearn.rls.kf('start', phi0, tg, mom, o);
    k = cellfun(@numel, mom.ix);
    b0 = [phi0.a; phi0.b; phi0.c];
    % the covariance matrix of the errors and the information matrix, from the sample
    T = size(Y, 1);
    U = zeros(T, 3);
    X = zeros(3, sum(k), T);
    for t = 1:T
        X(:, :, t) = blkdiag(Z{t, 1}', Z{t, 2}', Z{t, 3}');
        U(t, :) = Y(t, :) - (X(:, :, t)*b0)';
    end
    Sig = U'*U/T;
    W = zeros(sum(k));
    for t = 1:T
        W = W + X(:, :, t)'*(Sig\X(:, :, t))/T;
    end
    P = o.sigma_0*inv(W); %#ok<MINV>
    V = o.sigma_v*inv(W); %#ok<MINV>
    d0 = max([rel(K.Sigma, Sig), rel(K.P, P), rel(K.V, V), rel(R0.b, P(mom.ix{2}, mom.ix{2}))]);
    b = b0;
    phi = phi0;
    d = 0;
    for t = 1:T
        y = Y(t, :)';
        z = Z(t, :);
        use = 1:3;
        if t == 40                                 % one equation without data
            y(2) = NaN;
            use = [1 3];
        elseif t == 41                             % no data at all
            y(:) = NaN;
            use = [];
        end
        [phi, K, Rt] = hetlearn.rls.kf('step', K, phi, z, y);
        Xt = X(use, :, t);
        Pi = inv(P) + Xt'*(Sig(use, use)\Xt);
        b = Pi\(P\b + Xt'*(Sig(use, use)\reshape(y(use), [], 1)));
        P = o.rho^2*inv(Pi) + V; %#ok<MINV>
        b = b0 + o.rho*(b - b0);
        d = max([d, rel([phi.a; phi.b; phi.c], b), rel(K.P, P), rel(Rt.c, P(mom.ix{3}, mom.ix{3}))]);
    end
    moved = max(abs(b - b0));
    R = add(R, nm, d0 < 1e-10 && d < 1e-9 && moved > 0.01, ...
        sprintf('start %.2g, %d quarters %.2g; the beliefs move by %.2g', d0, T, d, moved));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L5: Kalman filter without shocks to the coefficients = Bayesian regression on the whole sample';
try
    [Z, Y, mom, tg, phi0] = sur_data(5, 400);
    q = o;
    q.rho = 1;
    q.sigma_v = 0;
    [K, ~] = hetlearn.rls.kf('start', phi0, tg, mom, q);
    phi = phi0;
    P0 = K.P;
    A = inv(P0);
    r = P0\[phi0.a; phi0.b; phi0.c];
    for t = 1:size(Y, 1)
        [phi, K] = hetlearn.rls.kf('step', K, phi, Z(t, :), Y(t, :)');
        X = blkdiag(Z{t, 1}', Z{t, 2}', Z{t, 3}');
        A = A + X'*(K.Sigma\X);
        r = r + X'*(K.Sigma\Y(t, :)');
    end
    d = max(rel([phi.a; phi.b; phi.c], A\r), rel(K.P, inv(A)));
    R = add(R, nm, d < 1e-9, sprintf('largest relative difference %.2g', d));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L6: Kalman filter: steady gain of the local level model; separate equations; units do not matter';
try
    rs = RandStream('mt19937ar', 'Seed', 6);
    T = 3000;
    y = 0.4 + randn(rs, T, 1);
    g = 0.05;
    q = struct('rho', 1, 'sigma_v', g^2, 'sigma_0', 1, 'errors', 'joint');
    one = struct('zz', 1, 'zy', mean(y), 'yy', mean(y.^2), 'ix', {{1}});
    [K, ~] = hetlearn.rls.kf('start', struct('m', 0.1), {'m'}, one, q);
    phi = struct('m', 0.1);
    for t = 1:T
        old = phi.m;
        [phi, K] = hetlearn.rls.kf('step', K, phi, {1}, y(t));
    end
    G = (phi.m - old)/(y(T) - old);
    p = g^2/2 + g*sqrt(1 + g^2/4);               % p^2/(1 + p) = g^2
    dg = abs(G - p/(1 + p));
    % separate equations
    [Z, Y, mom, tg, phi0] = sur_data(7, 200);
    q = o;
    q.errors = 'separate';
    K = hetlearn.rls.kf('start', phi0, tg, mom, q);
    phi = phi0;
    Ki = cell(1, 3);
    pi1 = phi0;
    for i = 1:3
        j = mom.ix{i};
        mi = struct('zz', mom.zz(j, j), 'zy', mom.zy(j, i), 'yy', mom.yy(i, i), 'ix', {{1:numel(j)}});
        Ki{i} = hetlearn.rls.kf('start', phi0, tg(i), mi, o);
    end
    % the second variable in other units: its equation, and the regressors that contain it, times 100
    s = 100;
    S = {[1; 1], [s; 1; s], [s]}; %#ok<NBRAK2>          % scale of the coefficients (see sur_data)
    [Zs, Ys, moms, ~, phis] = sur_data(7, 200, s);
    Ks = hetlearn.rls.kf('start', phis, tg, moms, o);
    Kj = hetlearn.rls.kf('start', phi0, tg, mom, o);
    pj = phi0;
    ps = phis;
    ds = 0;
    du = 0;
    for t = 1:200
        [phi, K] = hetlearn.rls.kf('step', K, phi, Z(t, :), Y(t, :)');
        for i = 1:3
            [pi1, Ki{i}] = hetlearn.rls.kf('step', Ki{i}, pi1, Z(t, i), Y(t, i));
        end
        [pj, Kj] = hetlearn.rls.kf('step', Kj, pj, Z(t, :), Y(t, :)');
        [ps, Ks] = hetlearn.rls.kf('step', Ks, ps, Zs(t, :), Ys(t, :)');
        ds = max([ds; abs(phi.a - pi1.a); abs(phi.b - pi1.b); abs(phi.c - pi1.c)]);
        f = [Z{t, 1}'*pj.a - Zs{t, 1}'*ps.a; s*(Z{t, 2}'*pj.b) - Zs{t, 2}'*ps.b; Z{t, 3}'*pj.c - Zs{t, 3}'*ps.c];
        du = max(du, max(abs(f)));
    end
    R = add(R, nm, dg < 1e-10 && ds < 1e-11 && du < 1e-8 && numel(S) == 3, ...
        sprintf('gain %.5f (difference %.2g); one by one %.2g; forecasts in other units %.2g', G, dg, ds, du));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L7: Kalman filter with sigma_v = g^2 and rho = 1 stays close to least squares with a small constant gain g';
try
    rs = RandStream('mt19937ar', 'Seed', 8);
    T = 20000;
    x = zeros(T, 1);
    for t = 2:T
        x(t) = 0.1 + 0.8*x(t-1) + randn(rs);
    end
    c = zeros(1, 3);
    gs = [0.04 0.01 0.0025];
    for j = 1:3
        g = gs(j);
        Q = [ones(T-1, 1), x(1:T-1)];
        M = Q'*Q/(T - 1);
        one = struct('zz', M, 'zy', Q'*x(2:T)/(T - 1), 'yy', mean(x(2:T).^2), 'ix', {{1:2}});
        b0 = M\one.zy;
        K = hetlearn.rls.kf('start', struct('x', b0), {'x'}, one, ...
            struct('rho', 1, 'sigma_v', g^2, 'sigma_0', g, 'errors', 'joint'));
        pk = struct('x', b0);
        pr = b0;
        Rr = M;
        [ek, er] = deal(zeros(T, 1));
        for t = 2:T
            [pk, K] = hetlearn.rls.kf('step', K, pk, {[1; x(t-1)]}, x(t));
            [pr, Rr] = hetlearn.rls.update(pr, Rr, [1; x(t-1)], x(t), g);
            ek(t) = pk.x(2) - b0(2);
            er(t) = pr(2) - b0(2);
        end
        c(j) = 1 - norm(ek - er)/norm(er);         % 1 = the same path
    end
    R = add(R, nm, all(diff(c) > 0) && c(3) > 0.85, sprintf(['1 - distance between the two paths of the slope, ' ...
        'relative to its movements: %.3f, %.3f, %.3f for g = %.4g, %.4g, %.4g'], c, gs));
catch err
    R = add(R, nm, false, where(err));
end
end


function [Z, Y, mom, tg, phi0] = sur_data(seed, T, s)
% three equations with different regressors and correlated errors: a on [1, a(-1)], b on [1, a(-1), b(-1)], c on b(-1);
% s: the unit of b (its equation and the regressors b(-1) times s)
if nargin < 3
    s = 1;
end
rs = RandStream('mt19937ar', 'Seed', seed);
C = chol([1 0.5 0.2; 0.5 1 -0.3; 0.2 -0.3 0.7], 'lower');
x = zeros(T + 1, 3);
for t = 2:T + 1
    u = C*randn(rs, 3, 1);
    x(t, :) = [0.1 + 0.6*x(t-1, 1) + u(1), 0.2 - 0.3*x(t-1, 1) + 0.5*x(t-1, 2) + u(2), 0.4*x(t-1, 2) + u(3)];
end
x(:, 2) = s*x(:, 2);
Y = x(2:end, :);
Z = cell(T, 3);
G = zeros(T, 9);
for t = 1:T
    Z(t, :) = {[1; x(t, 1)], [1; x(t, 1); x(t, 2)], x(t, 2)};
    G(t, :) = [1, x(t, 1), 1, x(t, 1), x(t, 2), x(t, 2), Y(t, :)];
end
G = G'*G/T;
mom = struct('zz', G(1:6, 1:6), 'zy', G(1:6, 7:9), 'yy', G(7:9, 7:9), 'ix', {{1:2, 3:5, 6}});
tg = {'a', 'b', 'c'};
phi0 = struct('a', [0; 0.5], 'b', [0.1*s; -0.1*s; 0.4], 'c', 0.3/s);
end


function r = rel(A, B)
r = max(abs(A(:) - B(:)))/max(abs(B(:)));
end


% =========================================================================================
function R = toy(R, here)
toyDir = fullfile(here, 'toy_nk');
if exist(fullfile(toyDir, 'data', 'nk3_database.csv'), 'file') ~= 2
    addpath(toyDir);
    build_toy_database();
end
run = @(cfg) hetlearn.run(cfg, 'save', false, 'quiet', true);
base = struct('model', toyDir);
base.forecast = struct('origin', qq(2020, 4), 'horizon', 12);
base.expectations = struct('mode', 'switching', 'variables', {{'y', 'pie'}});
base.switching.intensity = 0.25;
base.projection.facility = 'none';
base.gain = struct('rule', 'constant', 'value', 0.05);
hz = qq(2021, 1):qq(2023, 4);
rs = RandStream('mt19937ar', 'Seed', 11);
base.shocks.add = {{'e_g', hz, randn(rs, 12, 1)}, {'e_u', hz, 0.5*randn(rs, 12, 1)}};
lv = {'y', 'pie'};

nm = 'rules L8: toy, beliefs.update = sac, a gain for each variable: recorded beliefs = an independent loop on the data of the run';
try
    c = base;
    c.id = 'rules_sac';
    c.beliefs.update = 'sac';
    c.gain.by_var = struct('pie', 0.1);
    gains = struct('y', 0.05, 'pie', 0.1);
    res = run(c);
    m = re_model(c);
    d = 0;
    for v = lv
        x = v{1};
        [a, b, w] = re_autocorrelation(m, x);
        d = max(d, sac_loop(res, x, a, b, w, gains.(x)));
    end
    rd = res.dates.record;
    mv = max(abs(res.learning.pie.beta_pie(rd) - b));
    R = add(R, nm, d < 1e-10 && height(res.events) == 0 && mv > 0.02, ...
        sprintf('largest difference %.2g over %d quarters; the autocorrelation of pie moves by %.2g', d, numel(rd), mv));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L9: toy, beliefs.update = kf with AR(2) PLMs: recorded beliefs = an independent filter on the data of the run';
try
    c = base;
    c.id = 'rules_kf';
    c.beliefs.update = 'kf';
    c.beliefs.plm.default = 'ar2';
    c.beliefs.kf = struct('rho', 0.97, 'sigma_v', 0.003, 'sigma_0', 0.03);
    res = run(c);
    [d, mv] = kf_loop(res, re_model(c), lv, 2, c.beliefs.kf);
    nan = all(isnan(res.learning.pie.gain(res.dates.record)));
    R = add(R, nm, d < 1e-9 && mv > 0.02 && nan && height(res.events) == 0, sprintf(['largest difference %.2g over %d quarters; the ' ...
        'coefficients move by %.2g; no gain recorded %d'], d, numel(res.dates.record), mv, nan));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L9: toy, kf with refused beliefs: the independent filter that skips these quarters';
try
    c = base;
    c.id = 'rules_kf_refused';
    c.expectations.mode = 'learning';
    c.projection.facility = 'alm';
    c.beliefs.update = 'kf';
    c.beliefs.kf = struct('rho', 1, 'sigma_v', 1, 'sigma_0', 1);
    c.shocks.add = {{'e_g', hz, 0.4*randn(rs, 12, 1)}, {'e_u', hz, 0.2*randn(rs, 12, 1)}};
    out = zeros(1, 2);
    d = zeros(1, 2);
    for i = 1:2                                    % two types; the same as types RE and BR
        res = run(c);
        e = cellfun(@(s) double(str2dat(s)), res.events.date(strcmp(res.events.type, 'projection_alm')));
        out(i) = numel(e);
        d(i) = kf_loop(res, re_model(c), lv, 1, c.beliefs.kf, e);
        c.expectations.types = {struct('name', 'RE', 'kind', 're'), struct('name', 'BR', 'kind', 'plm')};
        c.id = 'rules_kf_refused_types';
    end
    R = add(R, nm, all(out > 0) && height(res.events) == out(2) && all(d < 1e-8), sprintf(['%d refusals with two types, %d with the types ' ...
        'spelled out; largest difference %.2g and %.2g'], out, d));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L9: toy, kf: a regressor measured from another origin gives the same forecasts';
try
    f = cell(1, 2);
    for i = 1:2
        c = base;
        c.id = sprintf('rules_kf_origin%d', i);
        c.expectations.variables = {'y'};
        c.beliefs.update = 'kf';
        c.beliefs.kf = struct('rho', 0.97, 'sigma_v', 0.003, 'sigma_0', 0.03);
        z = {'pie', 'shifted'};
        if i == 2
            c.beliefs.plm.derived.shifted = 'pie + 2';
        end
        c.beliefs.plm.by_var.y = struct('regressors', {{'y{-1}', [z{i} '{-1}']}}, 'constant', true);
        res = run(c);
        rd = res.dates.record;
        L = res.learning.y;                        % L.params: constant, coefficients of y{-1} and of the other variable
        f{i} = [L.fBR(rd), L.(L.params{3})(rd), L.(L.params{1})(rd)];
    end
    d = max(abs(f{1}(:, 1:2) - f{2}(:, 1:2)), [], 'all');
    a = max(abs(f{1}(:, 3) - f{2}(:, 3) - 2*f{2}(:, 2)));
    mv = max(abs(f{1}(:, 2) - f{1}(1, 2)));
    R = add(R, nm, d < 1e-9 && a < 1e-9 && mv > 1e-3, sprintf('largest difference %.2g, of the constant %.2g; the coefficient moves by %.2g', ...
        d, a, mv));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L10: toy, types RE and BR spelled out = the two-type runs with sac and kf';
try
    txt = {};
    ok = true;
    for u = {'sac', 'kf'}
        c = base;
        c.id = ['rules_two_' u{1}];
        c.beliefs.update = u{1};
        r2 = run(c);
        c.id = ['rules_types_' u{1}];
        c.expectations.types = {struct('name', 'RE', 'kind', 're'), struct('name', 'BR', 'kind', 'plm')};
        rN = run(c);
        d = 0;
        for f = reshape(fieldnames(r2.paths), 1, [])
            d = max(d, sdiff(r2.paths.(f{1}), rN.paths.(f{1})));
        end
        for v = lv
            A = r2.learning.(v{1});
            B = rN.learning.([v{1} '__BR']);
            for p = A.params
                d = max([d, sdiff(A.(p{1}), B.([p{1} '__BR'])), sdiff(A.(['R_' p{1}]), B.(['R_' p{1} '__BR']))]);
            end
            d = max(d, sdiff(A.n2, rN.learning.(v{1}).n_BR));
        end
        ok = ok && d < 1e-9;
        txt{end+1} = sprintf('%s %.2g', u{1}, d); %#ok<AGROW>
    end
    R = add(R, nm, ok, ['largest difference: ' strjoin(txt, ', ')]);
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L11: toy, sac and kf from a training sample, from user values and from the learning equilibrium';
try
    c = base;
    c.expectations.variables = {'pie'};
    c.history.learn = false;                       % the initial beliefs apply at the origin
    c.forecast.horizon = 1;
    c = rmfield(c, 'shocks');
    o4 = qq(2020, 4);
    % training sample
    tr = [qq(2002, 1), qq(2009, 4)];
    c.beliefs.update = 'sac';
    c.beliefs.init = struct('method', 'training_ols', 'training_range', tr);
    c.id = 'rules_sac_training';
    r1 = run(c);
    x = r1.paths.pie(tr(1)-1:tr(2));
    a = mean(x);
    b = sum((x(2:end) - a).*(x(1:end-1) - a))/sum((x - a).^2);
    d(1) = max(abs([r1.learning.pie.beta_pie(o4) - b, r1.learning.pie.alpha_pie(o4) - a*(1 - b), ...
        r1.learning.pie.R_beta_pie(o4) - mean(x.^2)]));
    c.beliefs.update = 'kf';
    c.beliefs.kf = struct('rho', 0.97, 'sigma_v', 0.003, 'sigma_0', 0.03);
    c.id = 'rules_kf_training';
    r2 = run(c);
    Q = [ones(numel(x) - 1, 1), x(1:end-1)];
    q = Q\x(2:end);
    P = 0.03*mean((x(2:end) - Q*q).^2)*inv(Q'*Q/size(Q, 1)); %#ok<MINV>
    d(2) = max(abs([r2.learning.pie.beta_pie(o4) - q(2), r2.learning.pie.R_beta_pie(o4)/P(2, 2) - 1]));
    % user values
    c.beliefs.init = struct('method', 'user', 'values', struct('pie', struct('alpha', 0.1, 'beta', 0.5)));
    c.beliefs.update = 'sac';
    c.id = 'rules_sac_user';
    r3 = run(c);
    d(3) = max(abs([r3.learning.pie.beta_pie(o4) - 0.5, r3.learning.pie.alpha_pie(o4) - 0.1]));
    % the learning equilibrium: the same for least squares, sac and kf
    c.beliefs.init = struct('method', 'equilibrium');
    b = zeros(1, 3);
    for i = 1:3
        us = {'rls', 'sac', 'kf'};
        c.beliefs.update = us{i};
        c.id = ['rules_equilibrium_' us{i}];
        r4 = run(c);
        b(i) = r4.learning.pie.beta_pie(o4);
    end
    d(4) = max(abs(b - b(1)));
    R = add(R, nm, all(d < 1e-9), sprintf('sac from a sample %.2g, kf from a sample %.2g, user %.2g, equilibrium %.2g (beta %.4f)', ...
        d, b(1)));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L12: toy, projection facility: a refused update keeps the beliefs and the state of the filter';
try
    ctx = struct('opts', struct('projection', struct('facility', 'plm_alm')));
    [~, ctx] = small_context(ctx);
    S = struct('phi', struct('a', [0; 0.5], 'b', [0; 0.9]), 'R', struct('a', eye(2), 'b', eye(2)), 'kf', ...
        struct('BR', struct('targets', {{'a', 'b'}}, 'P', eye(4))));
    S.prev = struct('phi', S.phi, 'R', S.R, 'kf', S.kf);
    S.kf.BR.P = 2*eye(4);
    cand = struct('a', [0; 0.6], 'b', [0; 1.1]);
    RC = struct('a', 3*eye(2), 'b', 3*eye(2));
    [S1, ev] = hetlearn.engine.facility('plm', ctx, S, cand, RC, [true true], qq(2020, 1));
    ok = isequal(S1.phi, S.prev.phi) && isequal(S1.R, S.prev.R) && isequal(S1.kf, S.prev.kf) && numel(ev) == 1;
    T = rmfield(S, 'kf');
    T.prev = rmfield(S.prev, 'kf');
    [S2, ~] = hetlearn.engine.facility('plm', ctx, T, cand, RC, [true true], qq(2020, 1));
    ok2 = isequal(S2.phi.a, cand.a) && isequal(S2.phi.b, S.prev.phi.b);
    % a run in which the facility acts
    c = base;
    c.id = 'rules_kf_facility';
    c.projection.facility = 'plm_alm';
    c.beliefs.update = 'kf';
    c.beliefs.kf = struct('rho', 1, 'sigma_v', 0.2, 'sigma_0', 1);
    c.expectations.mode = 'learning';
    res = run(c);
    E = res.events;
    ne = sum(startsWith(cellstr(E.type), 'projection'));
    rd = res.dates.record;
    top = max(abs([res.learning.y.beta_y(rd); res.learning.pie.beta_pie(rd)]));
    R = add(R, nm, ok && ok2 && ne > 0 && top <= 1, sprintf(['kf refuses the whole type %d, least squares only the block %d; ' ...
        'run: %d refusals, largest slope %.4f'], ok, ok2, ne, top));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L13: toy, Kalman history: the beliefs of sac and kf = the independent loops on the filtered data';
try
    c = base;
    c.history = struct('mode', 'kalman');
    c.forecast.horizon = 4;
    c = rmfield(c, 'shocks');
    c.id = 'rules_kalman_sac';
    c.beliefs.update = 'sac';
    r1 = run(c);
    m = re_model(c);
    d = [0 0];
    for v = lv
        [a, b, w] = re_autocorrelation(m, v{1});
        d(1) = max(d(1), sac_loop(r1, v{1}, a, b, w, 0.05));
    end
    c.id = 'rules_kalman_kf';
    c.beliefs.update = 'kf';
    c.beliefs.plm.default = 'ar2';
    c.beliefs.kf = struct('rho', 0.97, 'sigma_v', 0.003, 'sigma_0', 0.03);
    r2 = run(c);
    [d(2), mv] = kf_loop(r2, re_model(c), lv, 2, c.beliefs.kf);
    R = add(R, nm, all(d < 1e-9) && mv > 0.02, sprintf('sac %.2g, kf %.2g over %d quarters', d, numel(r2.dates.record)));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L13: toy, log likelihood of hetlearn.estimate with sac and kf = the one of hetlearn.run (< 1e-7)';
try
    s = RandStream('mt19937ar', 'Seed', 13);
    txt = {};
    ok = true;
    for u = {'sac', 'kf', 'kf with three types'}
        c = estimation_cfg(toyDir, u{1});
        E = hetlearn.estimation.problem(c);
        d = 0;
        for k = 1:3
            x = near_start(E, s, 0.6);
            [ll, out] = hetlearn.estimation.likelihood(E, x);
            assert(isempty(out.reason), out.reason);
            d = max(d, abs(ll - run_loglik(c, E, x)));
        end
        x1 = x;
        x1(end) = E.start(end) + 0.5*(x(end) - E.start(end));
        moves = abs(hetlearn.estimation.likelihood(E, x1) - ll) > 1e-6;       % the last option (gain, rho) matters
        ok = ok && d < 1e-7 && moves;
        txt{end+1} = sprintf('%s %.2g (log likelihood %.3f, %s matters %d)', u{1}, d, ll, E.names{end}, moves); %#ok<AGROW>
    end
    R = add(R, nm, ok, strjoin(txt, '; '));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L16: toy, sac and kf in density draws, decomposition, evaluation on the inversion history, Ramsey continuation = direct runs';
try
    txt = {};
    ok = true;
    for u = {'sac', 'kf'}
        c = base;
        c.id = ['rules_stages_' u{1}];
        c.beliefs.update = u{1};
        if strcmp(u{1}, 'kf')
            c.beliefs.plm.default = 'ar2';
            c.beliefs.kf = struct('rho', 0.97, 'sigma_v', 0.003, 'sigma_0', 0.03);
        end
        [d, t] = stage_checks(c, {'density', 'decompose', 'inversion', 'ramsey'});
        ok = ok && all(d < 1e-10);
        txt{end+1} = [u{1} ': ' t]; %#ok<AGROW>
    end
    R = add(R, nm, ok, strjoin(txt, '; '));
catch err
    R = add(R, nm, false, where(err));
end
end


function c = estimation_cfg(toyDir, what)
c = struct('id', 'rules_estimation', 'model', toyDir, 'model_params', '');
c.expectations = struct('mode', 'switching', 'variables', {{'y', 'pie'}});
c.estimation.sample = [qq(2000, 1), qq(2029, 4)];
c.estimation.presample = 4;
c.estimation.params = {
    'kap',        'gamma',     0.05, 0.02, [], [], []
    'phi_pi',     'normal',    1.5,  0.25, 1.01, [], []
    'std_e_u',    'inv_gamma', 0.5,  2,    [], [], []};
if strcmp(what, 'sac')
    c.beliefs.update = 'sac';
    c.estimation.params(end+1, :) = {'gain.value', 'gamma', 0.03, 0.01, 0, 1, []};
else
    c.beliefs.update = 'kf';
    c.beliefs.plm.default = 'ar2';
    if contains(what, 'types')
        c.expectations.types = {struct('name', 'RE', 'kind', 're'), struct('name', 'BR', 'kind', 'plm'), ...
            struct('name', 'BL', 'kind', 'rule', 'rule', 'x{-1}')};
    end
    c.estimation.params(end+1:end+2, :) = {
        'beliefs.kf.sigma_v', 'gamma', 0.003, 0.001, 0, [], []
        'beliefs.kf.rho',     'beta',  0.9,   0.05,  0, 1,  []};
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
c.id = 'rules_run';
c = hetlearn.estimation.apply(c, E.par, x);
c.history = struct('mode', 'kalman');
c.beliefs.init.date = E.loglik_start;
c.forecast = struct('origin', E.last, 'horizon', 1);
r = hetlearn.run(c, 'save', false, 'quiet', true);
in = double(r.kalman.dates) >= double(E.loglik_start) - 1e-6 & double(r.kalman.dates) <= double(E.last) + 1e-6;
l = sum(r.kalman.llt(in));
end


function [S, ctx] = small_context(ctx)
% two AR(1) PLMs without a model
S = [];
e = @(t) struct('target', t, 'param_names', {{['alpha_' t], ['beta_' t]}}, 'reg_names', {{t}}, 'reg_lags', 1, 'constant', true);
ctx.sys = struct('eq', [e('a'), e('b')], 'maxlag', 1);
ctx.sys.targets = {'a', 'b'};
ctx.blocks = struct('eqs', {1, 2}, 'label', {'a', 'b'});
end


function m = re_model(cfg)
o = hetlearn.load_options(cfg);
m = hetlearn.load_model(hetlearn.load_spec(o.model), o);
end


function [a, b, v] = re_autocorrelation(m, x)
C = acf(m, 'order', 1);
k = strcmp(cellstr(C.RowNames), x);
C = double(C);
v = C(k, k, 1);
b = C(k, k, 2)/v;
a = real(access(m, 'steady-level').(x));
end


function d = sac_loop(res, x, a, b, v, g)
p = res.paths.(x);
L = res.learning.(x);
d = 0;
for t = reshape(res.dates.record, 1, [])
    e = p(t) - a;
    c = (1 - g)*b*v + g*(e*(p(t-1) - a) + b*0);     % numerator of the slope
    vn = (1 - g)*v + g*e^2;
    b = c/vn + b*(vn - (1 - g)*v - g*e^2)/vn;
    v = vn;
    a = a + g*e;
    d = max([d, abs(L.(['alpha_' x])(t) - a*(1 - b)), abs(L.(['beta_' x])(t) - b), abs(L.(['R_beta_' x])(t) - a^2 - v)]);
end
end


function [d, moved] = kf_loop(res, m, lv, p, o, refused)
% an independent filter: AR(p) PLMs with a constant of all variables lv together, information form; in the quarters refused
% beliefs and covariance matrix stay as they are
if nargin < 6
    refused = [];
end
n = numel(lv);
C = acf(m, 'order', p);
nm = cellstr(C.RowNames);
C = double(C);
k = cellfun(@(x) find(strcmp(nm, x)), lv);
ss = access(m, 'steady-level');
mu = cellfun(@(x) real(ss.(x)), lv)';
c = @(i, j, h) C(k(i), k(j), abs(h) + 1)*(h >= 0) + C(k(j), k(i), abs(h) + 1)*(h < 0);    % cov(x_i(t), x_j(t-h))
b0 = zeros(p + 1, n);
for i = 1:n
    A = zeros(p);
    r = zeros(p, 1);
    for q = 1:p
        r(q) = c(i, i, q);
        for s = 1:p
            A(q, s) = c(i, i, s - q);
        end
    end
    b0(2:end, i) = A\r;
    b0(1, i) = mu(i)*(1 - sum(b0(2:end, i)));
end
% covariance of the errors u_i = x_i - sum_q b_iq x_i(-q), deviations from the mean
Sig = zeros(n);
w = [-ones(1, n); b0(2:end, :)];
for i = 1:n
    for j = 1:n
        for q = 0:p
            for s = 0:p
                Sig(i, j) = Sig(i, j) + w(q + 1, i)*w(s + 1, j)*c(i, j, s - q);
            end
        end
    end
end
Q = inv(Sig);
W = zeros(n*(p + 1));
for i = 1:n
    for j = 1:n
        for q = 0:p
            for s = 0:p
                e = mu(i)^(q > 0)*mu(j)^(s > 0);
                if q > 0 && s > 0
                    e = e + c(i, j, s - q);
                end
                W((i - 1)*(p + 1) + q + 1, (j - 1)*(p + 1) + s + 1) = Q(i, j)*e;
            end
        end
    end
end
P = o.sigma_0*inv(W); %#ok<MINV>
V = o.sigma_v*inv(W); %#ok<MINV>
bar = b0(:);
b = bar;
d = 0;
moved = 0;
for t = reshape(res.dates.record, 1, [])
    X = zeros(n, n*(p + 1));
    y = zeros(n, 1);
    for i = 1:n
        x = res.paths.(lv{i});
        X(i, (i - 1)*(p + 1) + (1:p+1)) = [1, reshape(x(t - (1:p)), 1, [])];
        y(i) = x(t);
    end
    if ~any(abs(refused - double(t)) < 1e-6)
        A = inv(P) + X'*Q*X;
        b = A\(P\b + X'*(Q*y));
        b = bar + o.rho*(b - bar);
        P = o.rho^2*inv(A) + V; %#ok<MINV>
    end
    for i = 1:n
        L = res.learning.(lv{i});
        if ~isfield(L, 'params')                   % types spelled out
            L = res.learning.([lv{i} '__BR']);
        end
        j = (i - 1)*(p + 1) + (1:p+1);
        rec = cellfun(@(f) L.(f)(t), L.params);
        var = cellfun(@(f) L.(['R_' f])(t), L.params);
        d = max([d; abs(rec(:) - b(j)); abs(var(:)./diag(P(j, j)) - 1)]);
        moved = max(moved, max(abs(b(j) - bar(j))));
    end
end
end


function v = sdiff(a, b)
% largest difference of two Series on the dates of either; NaN in only one of them counts as Inf
v = 0;
for r = {a.Range, b.Range}
    x = a(r{1});
    y = b(r{1});
    e = abs(x(:) - y(:));
    e(isnan(x(:)) & isnan(y(:))) = 0;
    e(isnan(e)) = Inf;
    v = max([v; e]);
end
end


% =========================================================================================
function R = published(R, here)
nm = 'rules L14: Hommes and Zhu (2014), Phillips curve: the three learning equilibria (.3066, .7417, .9962)';
try
    want = [0.306623 0.741663 0.996241];                   % roots of eq. 3.10 of the paper with sigma_u = .003162
    c = struct('id', 'rules_nkpc', 'model', fullfile(here, 'models', 'nkpc'), 'model_params', '');
    c.expectations = struct('mode', 'learning', 'variables', {{'pi'}});
    c.beliefs.update = 'sac';
    c.param_values = struct('kap', 0.075, 'rho_x', 0.9, 'rho_u', 0, 'std_e_x', 0.01, 'std_e_u', 0.003162);
    [ctx, S, m] = economy(c);
    re = S.phi.pi(2);                                      % where the search starts: the RE moments
    a = zeros(1, 3);
    at = [re 0.1 want(2)];
    for k = 1:3
        S.phi.pi = [0; at(k)];
        phi = hetlearn.init.equilibrium(ctx, S, m);
        a(k) = phi.pi(2);
    end
    d = max(abs([a - want([3 1 2]), re - 0.86528]));
    R = add(R, nm, d < 1e-5, sprintf(['autocorrelation with rational expectations %.5f; from there to %.6f, from .10 to %.6f; the middle one ' ...
        'also reproduces itself (%.6f)'], re, a));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L14: the same economy with SAC learning: 100 paths from the start of Figure 5 go to the lower equilibrium; the upper one keeps its paths';
try
    b = learning_paths([0.028, 0.01], [0.028, 0], 0, 5000);        % mean and slope of the beliefs, quarters they rest on
    e = learning_paths([0.03, 0.004], [0.03, 0.996241], 2000, 5000);
    in = [mean(b > 0.1 & b < 0.6), mean(e > 0.98)];
    R = add(R, nm, all(in > 0.9) && abs(median(b) - 0.3066) < 0.03 && max([b; e]) < 1, sprintf(['median slope %.4f, %.0f percent of the ' ...
        'paths between .1 and .6; from the upper one %.0f percent stay above .98'], median(b), 100*in));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'rules L15: Hommes, Mavromatis, Ozden and Zhu (2023), three-equation model: learning equilibria for ten values of the persistence';
try
    rho = [0.1 0.25 0.4 0.5 0.6 0.65 0.75 0.8 0.9 0.95];
    want = [.1088 .3256 .7609 .8999 .9490 .9628 .9808 .9868 .9952 .9980; .1118 .3679 .8980 .9592 .9779 .9833 .9906 .9932 .9971 .9987];
    c = struct('id', 'rules_nk3eq', 'model', fullfile(here, 'models', 'nk3eq'), 'model_params', '');
    c.expectations = struct('mode', 'learning', 'variables', {{'y', 'pi'}});
    c.beliefs.update = 'sac';
    a = zeros(2, 10);
    for k = 1:10
        c.param_values = struct('phi', 1, 'lam', 0.99, 'gam', 0.04, 'fpi', 1.5, 'fy', 0.5, 'pibar', 0, 'rbar', 0, ...
            'rho', rho(k), 'std_e_g', 1, 'std_e_u', 0.5);
        [ctx, S, m] = economy(c);
        phi = hetlearn.init.equilibrium(ctx, S, m);
        a(:, k) = [phi.y(2); phi.pi(2)];
    end
    d = max(abs(a(:) - want(:)));
    R = add(R, nm, d < 1e-4, sprintf('largest difference %.2g; persistence .5: %.4f and %.4f (paper .9, .9592)', d, a(:, 4)));
catch err
    R = add(R, nm, false, where(err));
end
end


function [ctx, S, m] = economy(c)
% a model without data in its initial state
o = hetlearn.load_options(c);
spec = hetlearn.load_spec(o.model);
[m, info] = hetlearn.load_model(spec, o);
ctx = struct('opts', o, 'spec', spec, 'info', info, 'sys', info.sys, 'learnVars', {info.learnVars});
[S, ctx] = hetlearn.engine.state_init(ctx, m, []);
end


function b = learning_paths(start, beliefs, n, T)
% slopes that 100 economies have learned after T quarters: inflation = .99*(its forecast) + .075*y + u
rs = RandStream('mt19937ar', 'Seed', 7);
b = zeros(100, 1);
for i = 1:100
    x = start(1);
    y = start(2);
    a = beliefs(1);
    v = 0.0004;                                            % the variance that the beliefs contain (n quarters of them)
    phi = [a*(1 - beliefs(2)); beliefs(2)];
    M = [1 a; a a^2 + v*(n > 0)];
    e = randn(rs, T, 2);
    for t = 1:T
        a = M(1, 2);
        f = a + phi(2)^2*(x - a);
        y = 0.0004 + 0.9*y + 0.01*e(t, 1);
        xn = 0.99*f + 0.075*y + 0.003162*e(t, 2);
        [phi, M] = hetlearn.rls.sac(phi, M, [1; x], xn, 1/(n + t + 1));
        x = xn;
    end
    b(i) = phi(2);
end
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
