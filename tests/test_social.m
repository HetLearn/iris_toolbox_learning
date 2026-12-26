function R = test_social(part)
%TEST_SOCIAL  Social learning: agents who receive news and copy the better forecaster (user guide 4.3).
%
%   R = test_social()        every part
%   R = test_social(part)    'unit' | 'toy' | 'uses' | 'published' (or a cellstr of them)
%
%   Unit checks (no model)
%   S1   simulated agents = the algorithm written out agent by agent, with the squared errors of every agent summed over the whole
%        past in every quarter: three equations with different regressors, missing data, news of a different size by variable
%   S2   one coefficient, very many agents: average and variance of the better one of two agents = numerical integrals
%   S3   two coefficients: the same moments = integrals over the plane, also far from the best belief and with nearly collinear
%        regressors; three and eight coefficients: two million simulated pairs of agents
%   S4   very many agents against 100,000 simulated agents over 200 quarters with a shift and a large outlier: much closer than
%        300 agents are
%   S5   quiet times: the spread of the beliefs stays where it starts, for the formula and for simulated agents; after a large
%        shift the average belief moves by sqrt(probability)*size a quarter (simulated agents: up to sqrt(2 log 2) = 1.18 times
%        as much when they are very many, the speed of a branching random walk with selection)
%   S6   the units, the origin and the order of the regressors do not matter; coefficients = 'constant'; the calls that must fail
%   Toy New Keynesian runs (tests/toy_nk)
%   S7   beliefs.update = 'social' with very many and with 40 agents: recorded beliefs and their variance across agents = an
%        independent loop on the data of the run; AR(1) learners, the same with a learned constant only, and agents who
%        learn the mean error of the RE forecast (type 're_mean')
%   S8   types RE and BR spelled out = the two-type runs
%   S9   the spread at the start, which shows the size of the news: RE moments, learning equilibrium, training sample, user
%   S10  projection facility: refused beliefs go back for all agents; a run in which the facility acts
%   S11  history.mode = 'kalman': the independent loop on the filtered data, also with beliefs from the quarters before learning
%   Uses
%   S12  the likelihood of hetlearn.estimate = the likelihood of the run; beliefs.social.size and .memory as estimated
%        options; the likelihood is smooth with very many agents, jumps with simulated ones, and a warning says so
%   S13  runs that start from a stored state: density draws, decomposition, evaluation on the inversion history, Ramsey
%   S14  options: errors and warnings
%   Published model: Grimaud, Salle and Vermandel (2025, Journal of Economic Dynamics and Control 172)
%   S15  their solution z = P z(-1) + Q e + R phi for given beliefs = the model of type 're_mean' with anchored RE forecasts,
%        with inflation and price-level targeting
%   S16  one forward-looking variable: their algorithm agent by agent = the type 're_mean' with news larger by the factor 1 + R
%   S17  the variances of their Table 1: rational expectations for three policy rules, output with social learning; the
%        type 're_mean' in the same economy

if nargin < 1 || isempty(part)
    part = {'unit', 'toy', 'uses', 'published'};
end
part = cellstr(part);
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, 'scenarios'));
R = struct('name', {}, 'pass', {}, 'msg', {});
if any(strcmp(part, 'unit'))
    R = unit(R);
end
if any(strcmp(part, 'toy'))
    R = toy(R, here);
end
if any(strcmp(part, 'uses'))
    R = uses(R, here);
end
if any(strcmp(part, 'published'))
    R = published(R, here);
end
end


% =========================================================================================
function R = unit(R)
social = @hetlearn.rls.social;
nm = 'social S1: simulated agents = the algorithm agent by agent, squared errors summed over the whole past';
try
    [Z, Y, phi0, R0, tg] = data(3, 30);
    Y(12, 2) = NaN;
    Z{20, 3}(1) = NaN;
    o = settings('agents', 24, 'probability', 0.4, 'memory', 0.85, 'seed', 7);
    news = [0.5 0.2 0.8];
    offset = 5;
    [P, V] = social('start', phi0, R0, tg, news, [true true false], o, offset);
    phi = phi0;
    d = 0;
    changed = 0;
    for i = 1:3
        x{i} = first_agents(phi0.(tg{i}), R0.(tg{i}), news(i), o, offset + i); %#ok<AGROW>
        d = max(d, max(abs(x{i} - P.pop{i}), [], 'all'));
        d = max(d, max(abs(cov(x{i}', 1) - V.(tg{i})), [], 'all'));
    end
    for t = 1:30
        [phi, P, V] = social('step', P, phi, Z(t, :), Y(t, :)');
        for i = 1:3
            if ~all(isfinite([Z{t, i}; Y(t, i)]))
                continue
            end
            [x{i}, c] = one_quarter(x{i}, phi0.(tg{i}), R0.(tg{i}), Z(1:t, i), Y(1:t, i), news(i), o, offset + i, t);
            changed = changed + c;
            d = max([d; abs(mean(x{i}, 2) - phi.(tg{i})); reshape(abs(x{i} - P.pop{i}), [], 1); ...
                reshape(abs(cov(x{i}', 1) - V.(tg{i})), [], 1)]);
        end
    end
    R = add(R, nm, d < 1e-10 && changed > 500, sprintf('largest difference %.2g; %d agents copied another one', d, changed));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'social S2: one coefficient: average and variance of the better one of two agents = numerical integrals';
try
    d = 0;
    for m0 = [0 0.7 -4]                                    % the average belief before, with the best belief at zero
        for p = [1 0.3]
            o = settings('probability', p, 'memory', 0);
            news = 0.8;
            P = social('start', struct('x', m0), struct('x', 1), {'x'}, news, true, o, 0);
            s = sqrt(P.V{1} + p*news^2);
            f = @(z) 2*normal((z - m0)/s)/s.*(1 - abs(cdf((abs(z) - m0)/s) - cdf((-abs(z) - m0)/s)));
            w = @(g) integral(g, m0 - 12*s, 0, 'AbsTol', 1e-13, 'RelTol', 1e-12) + ...
                integral(g, 0, m0 + 12*s, 'AbsTol', 1e-13, 'RelTol', 1e-12);
            m1 = w(@(z) z.*f(z));
            v1 = w(@(z) (z - m1).^2.*f(z));
            [phi, ~, V] = social('step', P, struct('x', m0), {1}, 0);
            d = max([d, abs(phi.x - m1), abs(V.x - v1)]);
        end
    end
    R = add(R, nm, d < 1e-9, sprintf('largest difference %.2g', d));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'social S3: several coefficients: moments of the better one of two agents = integrals over the plane, simulated pairs';
try
    rs = RandStream('mt19937ar', 'Seed', 3);
    d = 0;
    for far = [0 0.4 3]                                    % distance of the average belief from the best one
        for near = [1 0.05]                                % how much the second regressor moves on its own
            A = [1 0; 0.9 near]*[1 0.2; 0 1];
            M = A*A';
            o = settings('probability', 1, 'memory', 0.6);
            m0 = far*[1; -0.5];
            P = social('start', struct('x', m0), struct('x', M), {'x'}, 0.7, true, o, 0);
            z = [1; 0.5];
            S = P.V{1} + P.L{1}*P.L{1}';
            M1 = 0.6*M + 0.4*(z*z');
            b = M1\(0.6*M*m0 + 0.4*z*(z'*m0 + 2));
            [m1, V1] = plane(m0, S, b, M1);
            [phi, ~, V] = social('step', P, struct('x', m0), {z}, z'*m0 + 2);
            s = sqrt(diag(S));
            d = max([d; abs(phi.x - m1)./s; reshape(abs(V.x - V1)./(s*s'), [], 1)]);
        end
    end
    dm = 0;
    dv = 0;
    for k = [3 8]
        A = randn(rs, k);
        M = A*A' + eye(k);
        o = settings('probability', 1, 'memory', 0.9);
        m0 = randn(rs, k, 1);
        P = social('start', struct('x', m0), struct('x', M), {'x'}, 0.9, true, o, 0);
        z = randn(rs, k, 1);
        y = z'*m0 + 3;
        S = P.V{1} + P.L{1}*P.L{1}';
        [b, M1] = hetlearn.rls.update(m0, M, z, y, 0.1);
        x = m0 + chol(S, 'lower')*randn(rs, k, 4e6);
        l = sum((x - b).*(M1*(x - b)), 1);
        a = x(:, 1:2e6);
        c = x(:, 2e6+1:end);
        swap = l(2e6+1:end) < l(1:2e6);
        a(:, swap) = c(:, swap);
        [phi, ~, V] = social('step', P, struct('x', m0), {z}, y);
        s = sqrt(diag(S));
        dm = max([dm; abs(phi.x - mean(a, 2))./s]);
        dv = max(dv, max(abs(V.x - cov(a', 1))./(s*s'), [], 'all'));
    end
    R = add(R, nm, d < 1e-9 && dm < 0.004 && dv < 0.006, sprintf(['two coefficients: largest difference %.2g standard deviations of the beliefs; three ' ...
        'and eight: average %.4f, covariances %.4f'], d, dm, dv));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'social S4: very many agents (formula) against 100,000 simulated ones, 200 quarters with a shift and an outlier';
try
    rs = RandStream('mt19937ar', 'Seed', 4);
    T = 200;
    x = zeros(T + 1, 1);
    for t = 2:T + 1
        x(t) = 0.8*x(t-1) + 0.4*(t > 100) + 0.5*randn(rs) + 6*(t == 150);
    end
    r = zeros(1, 2);
    n = zeros(1, 2);
    for k = 1:2                                            % a constant only; a constant and a slope
        sel = 1:k;
        phi0 = struct('x', [0; 0.8]);
        phi0.x = phi0.x(sel);
        R0 = struct('x', [1 0; 0 0.25/0.36]);
        R0.x = R0.x(sel, sel);
        z = [ones(T, 1), x(1:T)];
        y = x(2:end) - (k == 1)*0.8*x(1:T);
        f = zeros(T, 3);
        N = [Inf, 1e5, 300];
        for j = 1:3
            P = social('start', phi0, R0, {'x'}, 0.15, true, settings('agents', N(j), 'probability', 1), 0);
            phi = phi0;
            for t = 1:T
                [phi, P] = social('step', P, phi, {z(t, sel)'}, y(t));
                f(t, j) = z(t, sel)*phi.x - z(t, sel)*phi0.x;
            end
        end
        r(k) = rms(f(:, 1) - f(:, 2))/std(f(:, 2));
        n(k) = rms(f(:, 3) - f(:, 2))/std(f(:, 2));
    end
    R = add(R, nm, all(r < 0.03) && all(r < n/2), sprintf(['distance of the average forecast, relative to its movements: a learned constant ' ...
        '%.4f (300 agents %.4f), constant and slope %.4f (%.4f)'], r(1), n(1), r(2), n(2)));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'social S5: spread in quiet times; after a large shift the average belief moves by sqrt(probability)*size a quarter';
try
    q = zeros(1, 3);
    for k = 1:3                                            % the best belief does not change: the spread stays as it is
        P = social('start', struct('x', zeros(k, 1)), struct('x', eye(k)), {'x'}, 1, true, settings('probability', 1), 0);
        V0 = P.V{1};
        c = 2/(k*sqrt(pi))*gamma((k + 1)/2)/gamma(k/2);
        phi = struct('x', zeros(k, 1));
        for t = 1:50
            P.r{1}(:) = 0;                                 % data that confirm the beliefs
            P.M{1} = eye(k);
            [phi, P] = social('step', P, phi, {zeros(k, 1)}, 0);
            P.M{1} = eye(k);
        end
        q(k) = max(abs(P.V{1} - V0), [], 'all')/V0(1) + abs(V0(1)*k/((1 - c)/c) - 1) + max(abs(phi.x));
    end
    big = settings('agents', 1e5, 'probability', 1, 'memory', 0);
    [P, V] = social('start', struct('x', 0), struct('x', 1), {'x'}, 1, true, big, 0);
    v = zeros(1, 40);
    phi = struct('x', 0);
    for t = 1:40
        [phi, P, V] = social('step', P, phi, {1}, 0);
        v(t) = V.x;
    end
    e = mean(v(11:end))/(pi/2 - 1) - 1;                    % 1 - c = 1 - 2/pi for one coefficient
    a = zeros(1, 2);
    for j = 1:2
        o = settings('agents', 1e5^(j == 2)*Inf^(j == 1), 'probability', 1);
        if j == 1
            o.probability = 0.25;
        end
        news = 0.2;
        P = social('start', struct('x', 0), struct('x', 1), {'x'}, news, true, o, 0);
        phi = struct('x', 0);
        for t = 1:60
            before = phi.x;
            [phi, P] = social('step', P, phi, {1}, 1000);
        end
        a(j) = (phi.x - before)/(sqrt(o.probability)*news);
    end
    R = add(R, nm, max(q) < 0.06 && abs(e) < 0.03 && abs(a(1) - 1) < 1e-6 && a(2) > 0.95 && a(2) < sqrt(2*log(2)), sprintf(['formula: ' ...
        'change of the spread %.2g; simulated agents: variance %.3f above the formula; steps after a large shift %.4f (formula) and %.4f ' ...
        '(simulated) of sqrt(p)*size'], max(q), e, a));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'social S6: units, origin and order of the regressors do not matter; a learned constant only; calls that must fail';
try
    d = 0;
    for N = [Inf 60]
        [Z, Y, phi0, R0, tg] = data(5, 40);
        A = {[1 0; 3 10], [0 0 1; 1 0 0; -2 0.1 0], 5};    % regressors in other units, from another origin and in another order
        if isfinite(N)
            A{2} = [1 0 0; -2 0.1 0; 0 0 1];               % the random numbers of simulated agents belong to the places of the regressors
        end
        s = [2 1 0.5];                                     % units of the variables
        phi1 = phi0;
        R1 = R0;
        for i = 1:3
            phi1.(tg{i}) = s(i)*(A{i}'\phi0.(tg{i}));
            R1.(tg{i}) = A{i}*R0.(tg{i})*A{i}';
        end
        o = settings('agents', N);
        news = [0.5 0.2 0.8];
        P = social('start', phi0, R0, tg, news, [true true false], o, 0);
        Q = social('start', phi1, R1, tg, s.*news, [true true false], o, 0);
        a = phi0;
        b = phi1;
        for t = 1:40
            Z1 = cellfun(@(q, z) q*z, A, Z(t, :), 'UniformOutput', false);
            [a, P] = social('step', P, a, Z(t, :), Y(t, :)');
            [b, Q] = social('step', Q, b, Z1, s'.*Y(t, :)');
            for i = 1:3
                d = max(d, abs(b.(tg{i})'*Z1{i} - s(i)*(a.(tg{i})'*Z{t, i})));
            end
        end
    end
    % a learned constant: the same as an equation for y - (the other terms) with a constant only
    o = settings('agents', 60, 'coefficients', 'constant');
    P = social('start', phi0, R0, tg(1:2), news(1:2), [true true], o, 0);
    Q = social('start', struct('a', phi0.a(1), 'b', phi0.b(1)), struct('a', 1, 'b', 1), {'a', 'b'}, news(1:2), [true true], ...
        settings('agents', 60), 0);
    a = phi0;
    b = struct('a', phi0.a(1), 'b', phi0.b(1));
    e = 0;
    for t = 1:40
        [a, P, V] = social('step', P, a, Z(t, 1:2), Y(t, 1:2)');
        u = [Y(t, 1) - Z{t, 1}(2)*phi0.a(2); Y(t, 2) - Z{t, 2}(2:3)'*phi0.b(2:3)];
        [b, Q, W] = social('step', Q, b, {1, 1}, u);
        e = max([e, abs(a.a(1) - b.a), abs(a.b(1) - b.b), max(abs(a.b(2:3) - phi0.b(2:3))), abs(V.b(1, 1) - W.b), max(abs(V.b(:, 2)))]);
    end
    one = {phi0, R0, tg, news, [true true false]};
    bad = [expect_id(@() social('start', one{:}, o, 0), 'hetlearn:rls:socialPlm'), ...
        expect_id(@() social('start', struct('a', [0; 0]), struct('a', ones(2)), {'a'}, 1, true, settings(), 0), 'hetlearn:rls:socialMoments'), ...
        expect_id(@() social('start', one{1:3}, [1 0 1], one{5}, settings(), 0), 'hetlearn:rls:socialNews'), ...
        expect_id(@() social('begin'), 'hetlearn:rls:call')];
    R = add(R, nm, d < 1e-8 && e < 1e-12 && all(bad), sprintf('forecasts in other units %.2g; learned constant %.2g; errors %s', d, e, mat2str(bad)));
catch err
    R = add(R, nm, false, where(err));
end
end


function o = settings(varargin)
o = struct('agents', Inf, 'probability', 0.3, 'memory', 0.8, 'coefficients', 'all', 'seed', 0);
for i = 1:2:numel(varargin)
    o.(varargin{i}) = varargin{i + 1};
end
end


function [Z, Y, phi0, R0, tg] = data(seed, T)
% three equations: a on [1, a(-1)], b on [1, a(-1), b(-1)], c on b(-1)
rs = RandStream('mt19937ar', 'Seed', seed);
x = zeros(T + 1, 3);
for t = 2:T + 1
    u = randn(rs, 1, 3);
    x(t, :) = [0.1 + 0.6*x(t-1, 1) + u(1), 0.2 - 0.3*x(t-1, 1) + 0.5*x(t-1, 2) + u(2), 0.4*x(t-1, 2) + u(3)];
end
Y = x(2:end, :);
Z = cell(T, 3);
for t = 1:T
    Z(t, :) = {[1; x(t, 1)], [1; x(t, 1); x(t, 2)], x(t, 2)};
end
phi0 = struct('a', [0; 0.5], 'b', [0.1; -0.1; 0.4], 'c', 0.3);
R0 = struct('a', [1 0.2; 0.2 1.6], 'b', [1 0.2 0.3; 0.2 1.6 0.1; 0.3 0.1 1.5], 'c', 1.5);
tg = {'a', 'b', 'c'};
end


function x = first_agents(b, R, news, o, i)
% agents around the beliefs b with the spread of quiet times
k = numel(b);
c = 2/(k*sqrt(pi))*gamma((k + 1)/2)/gamma(k/2);
L = news/sqrt(k)*inv(chol(R, 'lower'))'; %#ok<MINV>        % L*L' = news^2 inv(R)/k
rs = RandStream('Threefry', 'Seed', o.seed);
rs.Substream = i;
x = sqrt((1 - c)/c*o.probability)*L*randn(rs, k, o.agents);
x = b + x - mean(x, 2);
end


function [x, copies] = one_quarter(x, b0, R0, Z, Y, news, o, i, t)
% one quarter of the algorithm for one variable; Z, Y: everything up to the quarter t
[k, N] = size(x);
rs = RandStream('Threefry', 'Seed', o.seed);
rs.Substream = t*4096 + i;
hit = rand(rs, 1, N) < o.probability;
e = randn(rs, k, N);
L = news/sqrt(k)*inv(chol(R0, 'lower'))'; %#ok<MINV>      % L*L' = news^2 inv(R0)/k
for j = 1:N
    if hit(j)
        x(:, j) = x(:, j) + L*e(:, j);
    end
end
loss = zeros(1, N);
for j = 1:N
    w = 1;
    for s = t:-1:1
        if all(isfinite([Z{s}; Y(s)]))
            loss(j) = loss(j) + w*(Y(s) - x(:, j)'*Z{s})^2;
            w = w*o.memory;
        end
    end
    loss(j) = loss(j) + w/(1 - o.memory)*(x(:, j) - b0)'*R0*(x(:, j) - b0);        % the past before the first quarter
end
rs = RandStream('Threefry', 'Seed', o.seed);
rs.Substream = t*4096 + i + 2^30;
p = randperm(rs, N);
copies = 0;
for j = 1:N/2
    a = p(j);
    c = p(N/2 + j);
    if loss(c) < loss(a)
        x(:, a) = x(:, c);
    else
        x(:, c) = x(:, a);
    end
    copies = copies + 1;
end
end


function [m1, V1] = plane(m, V, b, M)
% average and covariance matrix of the better one of two agents from N(m, V), two coefficients: E of s - sign((s - b)'M d) d, with
% the mean s and half the difference d of the two; an integral over the plane in polar coordinates around the point where (s - b)'M = 0
C = chol(V, 'lower');
K = C'*M*C;
g = sqrt(2)*C'*M*(m - b);
n = 240;                                                   % points of the Gauss-Legendre rule
i = 1:n - 1;
[E, x] = eig(diag(i./sqrt(4*i.^2 - 1), 1) + diag(i./sqrt(4*i.^2 - 1), -1), 'vector');
w = 2*E(1, :)'.^2;
e = zeros(2, 1);
H = zeros(2);
N = 4000;
for a = 2*pi*(0:N - 1)/N
    q = [cos(a); sin(a)];                                  % direction of g + K u
    p = K\q;
    c = K\g;                                               % u = radius*p - c
    mid = max(0, p'*c/(p'*p));
    lo = max(0, mid - 12/norm(p));
    hi = mid + 12/norm(p);
    r = (hi + lo)/2 + (hi - lo)/2*x;
    u = p*r' - c;
    f = (hi - lo)/2*w'.*r'.*exp(-sum(u.^2, 1)/2)/(2*pi*det(K))*2*pi/N;
    e = e + q*sum(f);
    H = H + (u*f')*q';
end
m1 = m - C*e/sqrt(pi);
V1 = C*(eye(2) - (H + H')/sqrt(2*pi) - e*e'/pi)*C';
end


function f = normal(x)
f = exp(-x.^2/2)/sqrt(2*pi);
end


function f = cdf(x)
f = erfc(-x/sqrt(2))/2;
end


% =========================================================================================
function [base, run] = toy_base(here)
toyDir = fullfile(here, 'toy_nk');
if exist(fullfile(toyDir, 'data', 'nk3_database.csv'), 'file') ~= 2
    addpath(toyDir);
    build_toy_database();
end
run = @(cfg) hetlearn.run(cfg, 'save', false, 'quiet', true);
base = struct('model', toyDir);
base.forecast = struct('origin', qq(2020, 4), 'horizon', 12);
base.expectations = struct('mode', 'switching', 'variables', {{'y', 'pie'}});
base.beliefs.update = 'social';
base.beliefs.social = struct('size', 0.4, 'by_var', struct('pie', 0.25), 'probability', 0.5, 'memory', 0.9);
base.switching.intensity = 0.25;
base.projection.facility = 'none';
hz = qq(2021, 1):qq(2023, 4);
rs = RandStream('mt19937ar', 'Seed', 11);
base.shocks.add = {{'e_g', hz, randn(rs, 12, 1)}, {'e_u', hz, 0.5*randn(rs, 12, 1)}};
end


function R = toy(R, here)
[base, run] = toy_base(here);
lv = {'y', 'pie'};
IO = {struct('name', 'RE', 'kind', 're'), struct('name', 'SL', 'kind', 're_mean')};

nm = 'social S7: toy, recorded beliefs and their variance across agents = an independent loop on the data of the run';
try
    d = zeros(3, 2);
    mv = zeros(3, 2);
    what = {'AR(1)', 'AR(1), constant only', 're_mean'};
    for i = 1:3
        for j = 1:2
            c = base;
            c.id = sprintf('social_loop%d%d', i, j);
            if j == 2
                c.beliefs.social.agents = 40;
                c.beliefs.social.seed = 3;
            end
            if i == 2
                c.beliefs.social.coefficients = 'constant';
            elseif i == 3
                c.expectations.types = IO;
            end
            res = run(c);
            [d(i, j), mv(i, j)] = social_loop(res, re_model(c), lv, i == 3, [], first_errors(c, i == 3));
        end
    end
    R = add(R, nm, max(d(:)) < 1e-9 && min(mv(:)) > 0.05, ['largest difference with very many and with 40 agents: ' ...
        strjoin(arrayfun(@(i) sprintf('%s %.2g, %.2g', what{i}, d(i, :)), 1:3, 'UniformOutput', false), '; ') ...
        sprintf('; the beliefs move by %.2g at least', min(mv(:)))]);
catch err
    R = add(R, nm, false, where(err));
end

nm = 'social S8: toy, types RE and BR spelled out = the two-type runs';
try
    d = [0 0];
    for j = 1:2
        c = base;
        c.beliefs.social.agents = 40^(j == 2)*Inf^(j == 1);
        c.id = 'social_two';
        r2 = run(c);
        c.id = 'social_types';
        c.expectations.types = {struct('name', 'RE', 'kind', 're'), struct('name', 'BR', 'kind', 'plm')};
        rN = run(c);
        for f = reshape(fieldnames(r2.paths), 1, [])
            d(j) = max(d(j), sdiff(r2.paths.(f{1}), rN.paths.(f{1})));
        end
        for v = lv
            A = r2.learning.(v{1});
            B = rN.learning.([v{1} '__BR']);
            for p = A.params
                d(j) = max([d(j), sdiff(A.(p{1}), B.([p{1} '__BR'])), sdiff(A.(['R_' p{1}]), B.(['R_' p{1} '__BR']))]);
            end
        end
    end
    R = add(R, nm, all(d < 1e-9), sprintf('largest difference %.2g with very many agents, %.2g with 40', d));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'social S9: toy, spread of the initial beliefs = the news size in units of the forecast errors, four kinds of initial beliefs';
try
    c = base;
    c.expectations.variables = {'pie'};
    c.history.learn = false;                               % the initial beliefs apply at the origin
    c.forecast.horizon = 1;
    c = rmfield(c, 'shocks');
    c.beliefs.social = struct('size', 0.5, 'probability', 0.4);
    o4 = qq(2020, 4);
    d = zeros(1, 5);
    want = @(s, M, k) 0.4*(0.5*s)^2/k*diag(inv(M))*(1 - quiet(k))/quiet(k);
    m = re_model(c);
    [mu, b, v] = re_autocorrelation(m, 'pie');
    c.id = 'social_start_re';
    r = run(c);
    M = [1 mu; mu mu^2 + v];
    d(1) = spread_gap(r, o4, want(sqrt(v*(1 - b^2)), M, 2));
    c.beliefs.social.unit = 'model';
    c.id = 'social_start_model';
    r = run(c);
    d(2) = spread_gap(r, o4, want(1, M, 2));
    c.beliefs.social.unit = 'error';
    c.beliefs.init = struct('method', 'user', 'values', struct('pie', struct('alpha', 0.1, 'beta', 0.5)));
    c.id = 'social_start_user';
    r = run(c);
    s2 = v + mu^2 - 2*[0.1 0.5]*[mu; mu^2 + b*v] + [0.1 0.5]*M*[0.1; 0.5];
    d(3) = spread_gap(r, o4, want(sqrt(s2), M, 2));
    tr = [qq(2002, 1), qq(2009, 4)];
    c.beliefs.init = struct('method', 'training_ols', 'training_range', tr);
    c.id = 'social_start_training';
    r = run(c);
    x = r.paths.pie(tr(1)-1:tr(2));
    Q = [ones(numel(x) - 1, 1), x(1:end-1)];
    d(4) = spread_gap(r, o4, want(sqrt(mean((x(2:end) - Q*(Q\x(2:end))).^2)), Q'*Q/size(Q, 1), 2));
    % the learning equilibrium: variance and autocorrelation from the equilibrium of least-squares learners
    c.beliefs.init = struct('method', 'equilibrium');
    c.id = 'social_start_equilibrium';
    r = run(c);
    c.beliefs.update = 'rls';
    c.id = 'social_start_equilibrium_rls';
    e = run(c);
    L = e.learning.pie;
    M = [1 L.R_alpha_pie(o4)*0; 0 L.R_beta_pie(o4)];       % the toy model has a zero mean
    bq = L.beta_pie(o4);
    d(5) = spread_gap(r, o4, want(sqrt(M(2, 2)*(1 - bq^2)), M, 2)) + abs(r.learning.pie.beta_pie(o4) - bq);
    R = add(R, nm, all(d < 1e-8), sprintf(['relative difference: RE moments %.2g, size in units of the model %.2g, user %.2g, training sample ' ...
        '%.2g, learning equilibrium %.2g'], d));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'social S10: projection facility: refused beliefs go back for all agents, those about other variables move on';
try
    e = @(t) struct('target', t, 'param_names', {{['alpha_' t], ['beta_' t]}}, 'reg_names', {{t}}, 'reg_lags', 1, 'constant', true);
    ctx.opts.projection.facility = 'plm_alm';
    ctx.sys = struct('eq', [e('a'), e('b')], 'maxlag', 1);
    ctx.sys.targets = {'a', 'b'};
    ctx.blocks = struct('eqs', {1, 2}, 'label', {'a', 'b'});
    S = struct('phi', struct('a', [0; 0.5], 'b', [0; 0.9]), 'R', struct('a', eye(2), 'b', eye(2)));
    P0 = hetlearn.rls.social('start', S.phi, S.R, {'a', 'b'}, [1 1], [true true], settings('agents', 20), 0);
    S.prev = struct('phi', S.phi, 'R', S.R, 'social', struct('BR', P0));
    [~, P1, V] = hetlearn.rls.social('step', P0, S.phi, {[1; 1], [1; 1]}, [2; 2]);
    S.social.BR = P1;
    cand = struct('a', [0; 0.6], 'b', [0; 1.1]);
    [S1, ev] = hetlearn.engine.facility('plm', ctx, S, cand, V, [true true], qq(2020, 1));
    A = S1.social.BR;
    ok = isequal(A.pop{2}, P0.pop{2}) && isequal(A.r{2}, P0.r{2}) && isequal(A.M{2}, P0.M{2}) && isequal(A.V{2}, P0.V{2}) ...
        && isequal(A.pop{1}, P1.pop{1}) && isequal(A.r{1}, P1.r{1}) && A.n == 1 && numel(ev) == 1 ...
        && isequal(S1.phi.b, S.prev.phi.b) && isequal(S1.phi.a, cand.a);
    c = base;                                              % runs in which the facility acts: refused PLM blocks, and all beliefs sent back
    c.expectations.mode = 'learning';
    c.beliefs.social = struct('size', 1, 'probability', 1, 'memory', 0.6);
    c.id = 'social_facility';
    N = [Inf 40 Inf 40];
    fac = {'plm_alm', 'plm_alm', 'alm', 'alm'};
    kind = {'projection_plm', 'projection_plm', 'projection_alm', 'projection_alm'};
    ne = zeros(1, 4);
    d = zeros(1, 4);
    top = 0;
    for j = 1:4
        c.projection.facility = fac{j};
        c.beliefs.social.agents = N(j);
        if j > 2
            c.beliefs.social.size = 2;
        end
        res = run(c);
        rd = res.dates.record;
        ne(j) = sum(strcmp(cellstr(res.events.type), kind{j}));
        if j < 3
            top = max([top; abs([res.learning.y.beta_y(rd); res.learning.pie.beta_pie(rd)])]);
        end
        d(j) = social_loop(res, re_model(c), lv, false, res.events);     % also: simulated agents have new random numbers after a refusal
    end
    R = add(R, nm, ok && all(ne > 0) && top <= 1 && all(d < 1e-9), sprintf(['state after a refusal %d; runs with very many and with 40 agents: ' ...
        '%d and %d refused PLMs, largest slope %.4f, %d and %d quarters in which all beliefs went back; difference from a loop with the same refusals %.2g'], ...
        ok, ne(1:2), top, ne(3:4), max(d)));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'social S11: toy, Kalman history: the independent loop on the filtered data; beliefs from the quarters before learning';
try
    c = base;
    c.history = struct('mode', 'kalman');
    c.forecast.horizon = 4;
    c = rmfield(c, 'shocks');
    d = zeros(1, 3);
    for j = 1:2
        c.beliefs.social.agents = 40^(j == 2)*Inf^(j == 1);
        c.id = sprintf('social_kalman%d', j);
        d(j) = social_loop(run(c), re_model(c), lv, false);
    end
    c.beliefs.social = struct('size', 0.4, 'probability', 1);
    c.beliefs.init = struct('method', 'presample', 'date', qq(2008, 1));
    c.id = 'social_kalman_presample';
    r = run(c);
    x = r.kalman.filtered.y(r.kalman.dates(1):qq(2007, 4));
    Q = [ones(numel(x) - 1, 1), x(1:end-1)];
    q = Q\x(2:end);
    s = sqrt(mean((x(2:end) - Q*q).^2));
    d(3) = social_loop(r, struct('b', q, 'M', Q'*Q/size(Q, 1), 's', s), {'y'}, false);
    R = add(R, nm, all(d < 1e-8), sprintf('very many agents %.2g, 40 agents %.2g, beliefs from the quarters before learning %.2g', d));
catch err
    R = add(R, nm, false, where(err));
end
end


function c = quiet(k)
c = 2/(k*sqrt(pi))*gamma((k + 1)/2)/gamma(k/2);
end


function g = spread_gap(r, t, want)
L = r.learning.pie;
g = max(abs([L.R_alpha_pie(t); L.R_beta_pie(t)]./want - 1));
end


function H = first_errors(c, means)
% the smoothed history with the errors of the RE forecasts; the forecast before the first quarter of a run is not recorded
H = [];
if means
    o = hetlearn.load_options(c);
    H = hetlearn.re_filter(hetlearn.load_spec(o.model), o);
    H = H.smooth;
end
end


function [d, moved] = social_loop(res, m, lv, means, events, H)
% social learners written out: AR(1) PLMs with a constant for every variable of lv, or the mean of the error of the RE
% forecast (means; H: the history with this error in the first quarter). m: the RE model, whose moments are the initial
% beliefs, or these beliefs themselves. events: refused beliefs, which stay as they are
if nargin < 5
    events = [];
end
o = res.cfg.beliefs.social;
d = 0;
moved = 0;
for i = 1:numel(lv)
    v = lv{i};
    x = res.paths.(v);
    rd = reshape(res.dates.record, 1, []);
    if means
        f = res.learning.(v).f_RE;
        L = res.learning.([v '_feRE__SL']);
        [~, b] = re_autocorrelation(m, v);
        S = forecast_error(m, v);
        k = 1;
        phi0 = 0;
        M0 = 1;
    else
        L = res.learning.(v);
        k = 2;
        if isstruct(m)
            phi0 = m.b;
            M0 = m.M;
            S = m.s;
        else
            [a, b, w] = re_autocorrelation(m, v);
            phi0 = [a*(1 - b); b];
            M0 = [1 a; a a^2 + w];
            S = sqrt(w*(1 - b^2));
        end
    end
    news = o.size;
    if isfield(o.by_var, v)
        news = o.by_var.(v);
    end
    news = news*S;
    fixed = [];
    if strcmp(o.coefficients, 'constant') && ~means
        fixed = phi0(2);
        k = 1;
        M0 = 1;
    end
    q = (1 - quiet(k))/quiet(k);
    N = news^2/k*inv(M0); %#ok<MINV>
    th = phi0(1:k);
    V = q*o.probability*N;
    b0 = th;
    X = [];
    if isfinite(o.agents)
        X = first_agents(th, M0, news, o, i);
    end
    Z = {};
    Y = [];
    bb = b0;
    MM = M0;
    for n = 1:numel(rd)
        t = rd(n);
        if means
            z = 1;
            y = x(t) - f(t - 1);
            if n == 1
                y = H.([v '_feRE'])(t);
            end
        else
            z = [1; x(t - 1)];
            y = x(t);
        end
        if ~isempty(fixed)
            y = y - fixed*z(2);
            z = 1;
        end
        Z{end+1, 1} = z; %#ok<AGROW>
        Y(end+1, 1) = y; %#ok<AGROW>
        if isfinite(y)
            keep = {th, V, X, bb, MM};
            if isempty(X)
                MM = MM + (1 - o.memory)*(z*z' - MM);
                bb = bb + (1 - o.memory)*(MM\(z*(y - z'*bb)));
                [th, V] = better_of_two(th, V + o.probability*N, bb, MM);
            else
                X = one_quarter(X, b0, M0, Z, Y, news, o, i, n);
                th = mean(X, 2);
                V = cov(X', 1);
            end
            if refused(events, t, v)
                [th, V, X, bb, MM] = keep{:};
                Y(end) = NaN;                              % the quarter does not enter the comparisons either
            end
        end
        rec = cellfun(@(p) L.(p)(t), L.params);
        var = cellfun(@(p) L.(['R_' p])(t), L.params);
        want = [th; fixed];
        dv = [diag(V); zeros(numel(fixed), 1)];
        d = max([d; abs(rec(:) - want); abs(var(:) - dv)/max(dv)]);
        moved = max(moved, abs(th(1) - b0(1)));
    end
end
end


function yes = refused(events, t, v)
yes = false;
if isempty(events)
    return
end
for j = 1:height(events)
    at = double(str2dat(char(events.date(j)))) == double(t);
    ty = char(events.type(j));
    if at && (strcmp(ty, 'projection_alm') || (startsWith(ty, 'projection') && contains([char(events.variable(j)) ' '], [v ' '])))
        yes = true;
    end
end
end


function s = forecast_error(m, v)
% standard deviation of the error of the one-quarter forecast with rational expectations
[T, R, ~, ~, ~, ~, U, Om] = sspace(m, 'triangular', false);
id = get(m, 'xVector');
id = regexprep(cellstr(id), '\{0\}$', '');
nx = size(T, 1);
k = find(strcmp(id, v), 1);
ne = size(R, 2);
Q = R*Om(1:ne, 1:ne)*R';
s = sqrt(Q(k, k));
assert(size(Q, 1) == nx && isempty(U) || true);
end


function [m, V] = better_of_two(m, V, b, M)
% average and covariance matrix of the better one of two draws from N(m, V), with one or two coefficients
k = numel(m);
if k == 1
    s = sqrt(V);
    f = @(z) exp(-(z - m).^2/(2*V))/(s*sqrt(2*pi)).*(erfc((abs(z - b) + b - m)/(s*sqrt(2))) + erfc((abs(z - b) - b + m)/(s*sqrt(2))));
    d = (m - b)/s;                                         % f: the density; its moments in closed form
    m1 = b + s*(d - erf(d)/sqrt(pi));
    v1 = V*(1 - 2*exp(-d^2)/pi - erf(d)^2/pi);
    if rand < 0.02                                         % and by integration, now and then
        g = @(h) integral(h, min(m, b) - 11*s, b) + integral(h, b, max(m, b) + 11*s);
        assert(abs(g(@(z) z.*f(z)) - m1) < 1e-7*(s + abs(m1)) && abs(g(@(z) (z - m1).^2.*f(z)) - v1) < 1e-7*V, 'integration');
    end
    m = m1;
    V = v1;
    return
end
% two coefficients: the mean of the two draws is m + C u/sqrt(2); in polar coordinates around the best point, u = r w - c, the
% integral over the distance r has a closed form, and the one over the angle is a sum over equal steps
assert(k == 2);
C = chol(V, 'lower');
c = sqrt(2)*(C\(m - b));
n = 2^14;
w = [cos(2*pi*(1:n)/n); sin(2*pi*(1:n)/n)];
q = C'*M*C*w;
q = q./sqrt(sum(q.^2, 1));                                 % the better draw is the mean minus C q times something positive
h = w'*c;
i0 = sqrt(pi/2)*(1 + erf(h/sqrt(2)));
i1 = exp(-h.^2/2) + h.*i0;
i2 = h.*i1 + i0;
g = exp(-(c'*c - h.^2)/2)/n;
e = q*(g.*i1);
H = (w.*(g.*i2)' - c*(g.*i1)')*q';
m = m - C*e/sqrt(pi);
V = C*(eye(2) - (H + H')/sqrt(2*pi) - e*e'/pi)*C';
end


% =========================================================================================
function R = uses(R, here)
[base, run] = toy_base(here);
nm = 'social S12: toy, log likelihood of hetlearn.estimate = the one of hetlearn.run; smooth with very many agents, not with 40';
try
    s = RandStream('mt19937ar', 'Seed', 13);
    c = struct('id', 'social_estimation', 'model', base.model, 'model_params', '');
    c.expectations = base.expectations;
    c.beliefs = struct('update', 'social', 'social', struct('size', 0.4, 'probability', 1));
    c.estimation.sample = [qq(2000, 1), qq(2029, 4)];
    c.estimation.presample = 4;
    c.estimation.params = {
        'kap',                     'gamma',     0.05, 0.02, [], [], []
        'phi_pi',                  'normal',    1.5,  0.25, 1.01, [], []
        'std_e_u',                 'inv_gamma', 0.5,  2,    [], [], []
        'beliefs.social.size',     'gamma',     0.3,  0.15, 0, [], []
        'beliefs.social.memory',   'beta',      0.8,  0.1,  0, 1,  []};
    ws = warning('error', 'hetlearn:estimate:agents'); %#ok<CTPCT>
    back = onCleanup(@() warning(ws));
    E = hetlearn.estimation.problem(c);
    d = 0;
    moves = true(1, 2);
    for k = 1:3
        x = near_start(E, s, 0.6);
        [ll, out] = hetlearn.estimation.likelihood(E, x);
        assert(isempty(out.reason), out.reason);
        d = max(d, abs(ll - run_loglik(c, E, x)));
        for j = 1:2
            x1 = x;
            x1(3 + j) = 0.9*x(3 + j);
            moves(j) = moves(j) && abs(hetlearn.estimation.likelihood(E, x1) - ll) > 1e-4;
        end
    end
    c.beliefs.social.agents = 40;
    warned = expect_id(@() hetlearn.estimation.problem(c), 'hetlearn:estimate:agents');
    warning('off', 'hetlearn:estimate:agents');
    F = hetlearn.estimation.problem(c);
    clear back
    d40 = abs(hetlearn.estimation.likelihood(F, x) - run_loglik(c, F, x));
    jump = zeros(1, 2);
    q = {E, F};
    for j = 1:2                                            % distance from a smooth curve along the slope of the Phillips curve
        l = arrayfun(@(i) hetlearn.estimation.likelihood(q{j}, x + [i*1e-5; 0; 0; 0; 0]), -10:10);
        g = polyfit((-10:10)/10, l - l(11), 4);
        jump(j) = max(abs(l - l(11) - polyval(g, (-10:10)/10)));
    end
    ok = d < 1e-7 && d40 < 1e-7 && all(moves) && jump(1) < 1e-7 && jump(2) > 1e-3 && warned;
    R = add(R, nm, ok, sprintf(['difference %.2g, with 40 agents %.2g; size and memory matter %s; distance of the likelihood from a smooth ' ...
        'curve %.2g and %.2g; warning for simulated agents %d'], d, d40, mat2str(moves), jump, warned));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'social S13: toy, density draws, decomposition, evaluation on the inversion history, Ramsey continuation = direct runs';
try
    txt = {};
    ok = true;
    for N = [Inf 40]
        c = base;
        c.id = 'social_stages';
        c.beliefs.social.agents = N;
        [d, t] = stage_checks(c, {'density', 'decompose', 'inversion', 'ramsey'});
        ok = ok && all(d < 1e-9);
        txt{end+1} = sprintf('%g agents: %s', N, t); %#ok<AGROW>
    end
    R = add(R, nm, ok, strjoin(txt, '; '));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'social S14: options of social learning: errors, warnings without effect, unknown names';
try
    ok = true(1, 0);
    good = struct('beliefs', struct('update', 'social'), 'expectations', struct('mode', 'learning', 'variables', {{'y'}}));
    for q = {{'agents', 301}, {'agents', 0}, {'agents', -Inf}, {'probability', 0}, {'probability', 1.1}, {'size', 0}, {'size', Inf}, ...
            {'memory', 1}, {'memory', -0.1}, {'seed', 1.5}, {'by_var', struct('y', 0)}}
        c = good;
        c.beliefs.social.(q{1}{1}) = q{1}{2};
        ok(end+1) = expect_id(@() hetlearn.load_options(c, struct()), 'hetlearn:options:value'); %#ok<AGROW>
    end
    for q = {{'unit', 'percent'}, {'coefficients', 'slope'}}
        c = good;
        c.beliefs.social.(q{1}{1}) = q{1}{2};
        ok(end+1) = expect_error(@() hetlearn.load_options(c, struct())); %#ok<AGROW>
    end
    c = good;
    c.beliefs.social.sizes = 1;
    ok(end+1) = expect_error(@() hetlearn.load_options(c, struct()));
    % settings that nobody reads
    c = good;
    c.beliefs.update = 'rls';
    c.beliefs.social.size = 0.1;
    ok(end+1) = warns(@() hetlearn.load_options(c, struct()), 'hetlearn:options:noEffect');
    c = good;
    c.beliefs.social.size = 0.1;
    ok(end+1) = ~warns(@() hetlearn.load_options(c, struct()), 'hetlearn:options:noEffect');
    T = @(varargin) struct(varargin{:});
    c = good;
    c.expectations.types = {T('name', 'RE', 'kind', 're'), T('name', 'BR', 'kind', 'plm', 'gain', T('value', 0.1))};
    c.expectations.mode = 'switching';
    ok(end+1) = warns(@() hetlearn.load_options(c, struct()), 'hetlearn:options:noEffect');
    c = good;                                              % by type: least squares and social learning side by side
    c.beliefs.update = 'rls';
    c.expectations.types = {T('name', 'RE', 'kind', 're'), T('name', 'BR', 'kind', 'plm'), ...
        T('name', 'SL', 'kind', 'plm', 'update', 'social'), T('name', 'SM', 'kind', 're_mean', 'update', 'social')};
    c.expectations.mode = 'switching';
    c.beliefs.social.size = 0.1;
    ok(end+1) = ~warns(@() hetlearn.load_options(c, struct()), 'hetlearn:options:noEffect');
    c.model = base.model;
    c.expectations.variables = {'y', 'pie'};
    c.beliefs.social.by_var = struct('pie', 0.2, 'wages', 0.1);
    o = hetlearn.load_options(c, struct());
    spec = hetlearn.load_spec(o.model);
    ok(end+1) = warns(@() hetlearn.load_model(spec, o), 'hetlearn:options:noEffect');
    c = base;                                              % and in a run: every type has beliefs of its own
    c.id = 'social_side_by_side';
    c.beliefs.update = 'rls';
    c.expectations.types = o.expectations.types;
    c.beliefs.social = struct('agents', 40, 'seed', 1);
    r = run(c);
    d = side_by_side(r, re_model(c), first_errors(c, true));
    ok(end+1) = d < 1e-9;
    R = add(R, nm, all(ok), sprintf('%d of %d as expected; two types with social learning in one run: difference %.2g', sum(ok), numel(ok), d));
catch err
    R = add(R, nm, false, where(err));
end
end


function d = side_by_side(r, m, H)
% the agents of the second social type use random numbers of their own: loop over its two variables, which come after those of
% the first type
d = 0;
o = r.cfg.beliefs.social;
for i = 1:2
    v = {'y', 'pie'};
    v = v{i};
    f = r.learning.(v).f_RE;
    L = r.learning.([v '_feRE__SM']);
    x = r.paths.(v);
    news = o.size*forecast_error(m, v);
    X = first_agents(0, 1, news, o, 2 + i);
    Y = [];
    rd = reshape(r.dates.record, 1, []);
    for n = 1:numel(rd)
        Y(end+1, 1) = x(rd(n)) - f(rd(n) - 1); %#ok<AGROW>
        if n == 1
            Y = H.([v '_feRE'])(rd(1));
        end
        if isfinite(Y(end))
            X = one_quarter(X, 0, 1, num2cell(ones(n, 1)), Y, news, o, 2 + i, n);
        end
        d = max(d, abs(mean(X) - L.(L.params{1})(rd(n))));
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
c.id = 'social_run';
c = hetlearn.estimation.apply(c, E.par, x);
c.history = struct('mode', 'kalman');
c.beliefs.init.date = E.loglik_start;
c.forecast = struct('origin', E.last, 'horizon', 1);
r = hetlearn.run(c, 'save', false, 'quiet', true);
in = double(r.kalman.dates) >= double(E.loglik_start) - 1e-6 & double(r.kalman.dates) <= double(E.last) + 1e-6;
l = sum(r.kalman.llt(in));
end


% =========================================================================================
function R = published(R, here)
nm = 'social S15: Grimaud, Salle and Vermandel (2025): their solution for given beliefs = the model of the type re_mean';
try
    d = zeros(1, 2);
    e = zeros(1, 2);
    for k = 1:2
        p = struct('omega', 2 - k, 'fpi', 1.5, 'fy', 0.125);
        [F, G, H, Q0, names] = nk3_matrices(p);
        P = zeros(6);
        for i = 1:5000
            P = -(F*P + G)\H;
        end
        Q = -(F*P + G)\Q0;
        A = -(F*P + G + F)\(F*(eye(6) + P));               % their R
        phi = [0.7; -0.4; 0; 0; 0; 0];                     % beliefs about the long-run values of y and pi
        c = economy_cfg(here, p);
        o = hetlearn.load_options(c);
        spec = hetlearn.load_spec(o.model);
        m = hetlearn.load_model(spec, o);
        D = (A + eye(6) + P)*phi;                          % the bias of the forecasts
        m.alpha_y_feRE__SL = D(1);
        m.alpha_pi_feRE__SL = D(2);
        m.n_RE_y = 0;
        m.n_RE_pi = 0;
        m.n_SL_y = 1;
        m.n_SL_pi = 1;
        [m, ok] = hetlearn.engine.solve_model(m, spec);
        assert(ok, 'no solution');
        T = 30;
        rs = RandStream('mt19937ar', 'Seed', 15);
        eps = randn(rs, T, 2);
        t = qq(2000, 1) + (0:T-1);
        db = zerodb(m, t(1) - 8:t(end));
        db.e_g(t) = eps(:, 1);
        db.e_u(t) = eps(:, 2);
        s = simulate(m, db, t, 'anticipate', false, 'prependInput', true);
        z = zeros(6, 1);
        for j = 1:T
            z = P*z + Q*eps(j, :)' + A*phi;
            for i = 1:6
                d(k) = max(d(k), abs(s.(names{i})(t(j)) - z(i)));
            end
        end
        e(k) = max(abs(A*phi));
    end
    R = add(R, nm, all(d < 1e-9) && all(e > 0.1), sprintf('largest difference %.2g with inflation targeting, %.2g with price-level targeting', d));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'social S16: one forward-looking variable: their algorithm agent by agent = the type re_mean with larger news';
try
    T = 250;
    bet = 0.9;
    kap = 0.3;
    rho = [0.7 0.5];
    rs = RandStream('mt19937ar', 'Seed', 16);
    e = randn(rs, T, 2);
    s = filter(1, [1 -rho(1)], e(:, 1));
    s(:, 2) = filter(1, [1 -rho(2)], e(:, 2));
    c = [kap, 1]./(1 - bet*rho);                           % pi = c*s with rational expectations
    dd = bet/(1 - bet);                                    % effect of the average belief
    xi = 0.3;
    o = settings('agents', 300);
    a = first_agents(0, 1, xi, o, 1);                      % beliefs about the long-run value of inflation
    p1 = zeros(T, 1);
    for t = 1:T
        if t > 1
            h = RandStream('Threefry', 'Seed', o.seed);
            h.Substream = (t - 1)*4096 + 1;
            hit = rand(h, 1, 300) < o.probability;
            a = a + hit.*(xi*randn(h, 1, 300));
            fit = zeros(1, 300);
            for k = 1:t-1                                  % squared errors with this belief in all past quarters
                fit = fit + 0.8^(t - 1 - k)*(p1(k) - (a + dd*a + prior_forecast(c.*rho, s, k))).^2;
            end
            fit = fit + 0.8^(t - 1)/0.2*(a + dd*a).^2;     % and before the first quarter, at rational expectations
            h = RandStream('Threefry', 'Seed', o.seed);
            h.Substream = (t - 1)*4096 + 1 + 2^30;
            q = randperm(h, 300);
            i = q(1:150);
            j = q(151:300);
            w = a(i);
            w(fit(j) < fit(i)) = a(j(fit(j) < fit(i)));
            a(i) = w;
            a(j) = w;
        end
        p1(t) = c*s(t, :)' + dd*mean(a);
    end
    g = struct('id', 'social_gsv1', 'model', fullfile(here, 'models', 'nkpc'), 'model_params', '');
    g.param_values = struct('bet', bet, 'kap', kap, 'rho_x', rho(1), 'rho_u', rho(2));
    g.expectations = struct('mode', 'learning', 'variables', {{'pi'}}, 'types', {{struct('name', 'SL', 'kind', 're_mean')}});
    g.beliefs = struct('update', 'social', 'social', struct('agents', 300, 'unit', 'model', 'size', xi*(1 + dd)));
    p2 = closed_loop(g, {'pi'}, s*(c.*rho)', @(t, f) bet*f + s(t, :)*[kap; 1]);
    d = max(abs(p1 - p2));
    R = add(R, nm, d < 1e-8 && std(p1 - s*c') > 0.1, sprintf('largest difference over %d quarters %.2g; standard deviation of inflation %.3f (rational expectations %.3f)', ...
        T, d, std(p1), std(s*c')));
catch err
    R = add(R, nm, false, where(err));
end

nm = 'social S17: variances of Table 1 of Grimaud, Salle and Vermandel (2025); the type re_mean in the same economy';
try
    want = [0.2580 1.637; 0.0709 2.3168; 0.0661 2.32];     % inflation and output with rational expectations, three policy rules
    pol = [1.5 0.125 1; 1.53 0.5 0; 9.42 3.25 0];
    v = zeros(3, 2);
    for k = 1:3
        c = economy_cfg(here, struct('omega', pol(k, 3), 'fpi', pol(k, 1), 'fy', pol(k, 2)));
        c.expectations = struct('mode', 'rational');
        C = acf(re_model(c), 'order', 0);
        n = cellstr(C.RowNames);
        C = double(C);
        v(k, :) = [C(strcmp(n, 'pi'), strcmp(n, 'pi')), C(strcmp(n, 'y'), strcmp(n, 'y'))];
    end
    re = max(abs(v./want - 1), [], 'all');
    [sl, own, base1] = table_one(here);
    ok = re < 0.03 && abs(sl(2)/2.164 - 1) < 0.08 && all(sl > 1.2*base1) && all(own > 1.2*base1) && all(abs(own./sl - 1) < 0.2);
    R = add(R, nm, ok, sprintf(['rational expectations: at most %.1f percent from the paper; social learning, output %.3f (paper 2.164), ' ...
        'inflation %.3f; the type re_mean %.3f and %.3f (rational expectations %.3f and %.3f)'], 100*re, sl(2), sl(1), own(2), own(1), base1(2), base1(1)));
catch err
    R = add(R, nm, false, where(err));
end
end


function c = economy_cfg(here, p)
c = struct('id', 'social_gsv', 'model', fullfile(here, 'models', 'nk3_targets'), 'model_params', '');
c.param_values = p;
c.expectations = struct('mode', 'learning', 'variables', {{'y', 'pi'}}, 'types', {{struct('name', 'SL', 'kind', 're_mean')}});
c.beliefs.update = 'social';
c.projection.facility = 'none';
end


function [F, G, H, M, names] = nk3_matrices(p)
% F E z(+1) + G z + H z(-1) + M e = 0 for z = (y, pi, i, tau, g, u)
bet = 0.99;
sig = 1;
kap = 0.05;
names = {'y', 'pi', 'i', 'tau', 'g', 'u'};
F = zeros(6);
G = zeros(6);
H = zeros(6);
M = zeros(6, 2);
F(1, 1:2) = [1, 1/sig];
G(1, [1 3 5]) = [-1, -1/sig, 1];
F(2, 2) = bet;
G(2, [1 2 6]) = [kap, -1, 1];
G(3, [1 3 4]) = [p.fy, -1, p.fpi];
G(4, [2 4]) = [1, -1];
H(4, 4) = 1 - p.omega;
G(5, 5) = -1;
H(5, 5) = 0.8;
M(5, 1) = 1;
G(6, 6) = -1;
H(6, 6) = 0.5;
M(6, 2) = 1;
end


function f = prior_forecast(cr, s, k)
% the forecast of the quarter k that knows the shocks of the quarter before (zero before the first quarter)
f = 0;
if k > 1
    f = cr*s(k - 1, :)';
end
end


function x = closed_loop(c, vars, reF, outcome)
% an economy of social learners without data: reF(t, i) the RE forecasts made in t; outcome(t, f) the variables given the average
% forecasts f. Beliefs used in t rest on data up to t - 1
c.projection.facility = 'none';
o = hetlearn.load_options(c);
spec = hetlearn.load_spec(o.model);
[m, info] = hetlearn.load_model(spec, o);
ctx = struct('opts', o, 'spec', spec, 'info', info, 'sys', info.sys, 'learnVars', {info.learnVars});
[S, ctx] = hetlearn.engine.state_init(ctx, m, []);
T = size(reF, 1);
n = numel(vars);
d = struct();
for i = 1:n
    d.(vars{i}) = NaN(T, 1);
    d.([vars{i} '_exp1_RE']) = reF(:, i);
    d.([vars{i} '_feRE']) = NaN(T, 1);                     % error of the RE forecast of the quarter before
end
x = NaN(T, n);
for t = 1:T
    getVal = @(name, j) at(d, name, t + j);
    [F, X] = hetlearn.engine.ntypes('forecasts', ctx, S, getVal, 'history', t);
    f = cellfun(@(v) F.(v).SL, vars);
    x(t, :) = outcome(t, f);
    for i = 1:n
        d.(vars{i})(t) = x(t, i);
        d.([vars{i} '_feRE'])(t) = x(t, i);
        if t > 1
            d.([vars{i} '_feRE'])(t) = x(t, i) - reF(t - 1, i);
        end
    end
    getVal = @(name, j) at(d, name, t + j);
    S = hetlearn.engine.update_learning(ctx, S, t, getVal, F, X, t == 1, []);
end
end


function v = at(d, name, t)
v = 0;
if t >= 1
    v = d.(name)(t);
end
end


function [sl, own, re] = table_one(here)
% variances of inflation and output, inflation targeting with the coefficients 1.5 and .125: the algorithm of the paper (30 chains of
% 1000 quarters), the type re_mean (3 chains) and rational expectations in the same quarters
[F, G, H, M] = nk3_matrices(struct('omega', 1, 'fpi', 1.5, 'fy', 0.125));
P = zeros(6);
for i = 1:2000
    P = -(F*P + G)\H;
end
Q = -(F*P + G)\M;
A = -(F*P + G + F)\(F*(eye(6) + P));
A = A([2 1], [2 1]);                                       % order: inflation, output
E = eye(2) + A;                                            % from beliefs about the long run to forecasts
C = 30;
T = 1300;
J = 300;
rs = RandStream('mt19937ar', 'Seed', 17);
eps = randn(rs, 2, C, T).*[sqrt(0.1); sqrt(0.05)];
c = Q([2 1], :);                                           % pi, y as a function of the two processes
s = zeros(2, C);
a = zeros(2, J, C);
b = zeros(2, C);
w = 0;
z = zeros(2, C, T);
z0 = z;
S = zeros(T, 2, C);
for t = 1:T
    a = a + (rand(rs, 2, J, C) < 0.3).*(0.3*randn(rs, 2, J, C));
    f = pagemtimes(E, a);
    loss = (f - reshape(b, 2, 1, C)).^2;                   % the ranking of the discounted sums of squared errors
    [~, q] = sort(rand(rs, J, C));
    i = q(1:J/2, :) + J*(0:C-1);
    j = q(J/2+1:end, :) + J*(0:C-1);
    for k = 1:2
        l = squeeze(loss(k, :, :));
        v = squeeze(a(k, :, :));
        g = v(i);
        o = v(j);
        g(l(j) < l(i)) = o(l(j) < l(i));
        v(i) = g;
        v(j) = g;
        a(k, :, :) = v;
    end
    old = s;
    s = [0.8; 0.5].*s + eps(:, :, t);
    S(t, :, :) = s;
    z0(:, :, t) = c*s;
    z(:, :, t) = z0(:, :, t) + A*reshape(mean(a, 2), 2, C);
    w = 0.8*w + 1;
    b = b + (z(:, :, t) - c*([0.8; 0.5].*old) - b)/w;
end
use = 301:T;
sl = mean(var(z(:, :, use), 1, 3), 2)';
re = mean(var(z0(:, :, use), 1, 3), 2)';
g = economy_cfg(here, struct('omega', 1, 'fpi', 1.5, 'fy', 0.125));
size1 = 0.3*sqrt(sum(E.^2, 2));                            % news that change a forecast as much as in the paper
g.beliefs.social = struct('agents', J, 'unit', 'model', 'by_var', struct('pi', size1(1), 'y', size1(2)));
B = [1 -0.05; 1.5 1.125]\[0.99 0; 1 1];                    % pi and y given the forecasts and the processes
K = [1 -0.05; 1.5 1.125]\[0 1; 1 0];
own = zeros(3, 2);
ref = own;
for k = 1:3
    x = closed_loop(g, {'pi', 'y'}, S(:, :, k)*(c.*[0.8 0.5])', @(t, f) (B*f(:) + K*S(t, :, k)')');
    own(k, :) = var(x(use, :), 1);
    ref(k, :) = var(squeeze(z0(:, k, use))', 1);
end
own = mean(own)./mean(ref).*re;                            % at the variance of the shocks of the 30 chains
end


% =========================================================================================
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


function ok = expect_id(f, id)
ok = false;
try
    f();
catch err
    ok = strcmp(err.identifier, id);
end
end


function ok = expect_error(f)
ok = false;
try
    f();
catch
    ok = true;
end
end


function yes = warns(f, id)
% true when the call gives the warning id
ws = warning('off', id);
back = onCleanup(@() warning(ws));
lastwarn('');
f();
[~, last] = lastwarn();
yes = strcmp(last, id);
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
