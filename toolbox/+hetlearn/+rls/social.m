function varargout = social(cmd, varargin)
%SOCIAL  Social learning: many agents with their own beliefs, who receive news and copy the better forecaster.
%
%   [P, V]      = hetlearn.rls.social('start', phi, R, targets, news, constant, opts, offset)
%   [phi, P, V] = hetlearn.rls.social('step', P, phi, Z, Y)
%   P           = hetlearn.rls.social('keep', P, before, targets)
%
%   Arifovic, Bullard and Kostyshyna (2013, Economic Journal 123) and, for the long-run values of the
%   forecast variables only, Grimaud, Salle and Vermandel (2025, Journal of Economic Dynamics and Control
%   172). All agents use the same kind of PLM, and every agent has beliefs of its own about the
%   coefficients. In every quarter, separately for the PLM of each variable:
%     1. News. A share 'probability' of the agents changes its coefficients theta by a random amount.
%     2. Comparison. The accuracy of an agent's coefficients is the discounted sum of the squared errors they
%        would have made in the past, F = -sum_k memory^k (y_{t-k} - theta' z_{t-k})^2.
%     3. Copying. The agents meet in pairs, and both leave with the more accurate coefficients of the two.
%   The model uses the average belief of all agents.
%
%   Up to a constant F = -(theta - b)' M (theta - b)/(1 - memory), where b and M are the least-squares
%   coefficients and the second moments with the constant gain 1 - memory (as in hetlearn.rls.update). No past data
%   are stored, only M and r = M b, and the agents move toward b. The initial beliefs count as the past before the
%   first quarter.
%
%   Number of agents
%     finite  the agents are simulated, with random numbers that depend only on the seed and the quarter
%     Inf     very many agents, all of whom receive news in every quarter. The news has the covariance matrix p N,
%             where p is the option probability: the same variance in the population as news N for a share p
%             of the agents. The beliefs are described by an average m and a covariance matrix V. With
%             V~ = V + p N and, for one coefficient, d = (m - b)/sqrt(V~),
%                 m_new = m - sqrt(V~/pi) erf(d),    V_new = V~ (1 - (2 exp(-d^2) + erf(d)^2)/pi).
%             For several coefficients the same moments are one-dimensional integrals (function many below),
%             computed with an error below 1e-10. These are the formulas for normally distributed beliefs. The
%             average belief differs from that of 100,000 simulated agents (p = 1) by about a tenth of what 300
%             agents differ from them. Nothing is random, and the result is a smooth function of the parameters,
%             which an estimation needs. After a large shift the average belief moves by sqrt(p) times the size of
%             the news a quarter, however large the errors. Rare news (a small p with a finite number of agents) is
%             another case: most agents then stay close to the best beliefs and few are far away, so that they
%             disagree less than the formula says.
%
%   'start'  phi, R     structs by target: the initial beliefs, shared by all agents on average, and the second
%                       moments of the regressors
%            targets    cellstr: the PLMs of the type
%            news       size of the news by PLM: standard deviation of the change that it makes in the forecast
%                       of the variable, in the units of the model
%            constant   logical by PLM: the first coefficient is a constant
%            opts       beliefs.social: .agents, .probability, .memory, .coefficients, .seed
%            offset     number of PLMs of other types (their random numbers are not used again)
%     News about k coefficients has the covariance matrix N = news^2 inv(R)/k. It does not depend on the units
%     or the origin of the regressors. The beliefs start with the spread that news and copying lead to in quiet times.
%   'step'   one quarter: phi the average beliefs in force, Z, Y the regressors (cell) and the targets. A PLM with
%            missing data keeps its beliefs.
%   'keep'   the beliefs about some targets as they were in an earlier state (the projection facility)
%
%   State P: .targets, .free (the coefficients that are learned), .r (M b), .M, .L (N = L L'), .V, .pop
%   (the agents' coefficients, one column per agent), .n (quarters so far), .offset, .o. Output V: struct by target,
%   the covariance matrix of the beliefs across agents (in the records: the variances of the coefficients).
%
%   See also hetlearn.rls.update, hetlearn.rls.kf, hetlearn.engine.update_learning.

switch cmd
    case 'start'
        [varargout{1:2}] = start(varargin{:});
    case 'step'
        [varargout{1:3}] = step(varargin{:});
    case 'keep'
        varargout{1} = keep(varargin{:});
    otherwise
        error('hetlearn:rls:call', 'Unknown call hetlearn.rls.social(''%s'', ...).', cmd);
end
end


% =========================================================================
function [P, V] = start(phi, R, tg, news, constant, o, offset)
tg = reshape(tg, 1, []);
n = numel(tg);
c = cell(1, n);
P = struct('targets', {tg}, 'free', {c}, 'r', {c}, 'M', {c}, 'L', {c}, 'V', {c}, 'pop', {c}, 'n', 0, 'offset', offset, 'o', o);
for i = 1:n
    b = phi.(tg{i})(:);
    f = 1:numel(b);
    if strcmp(o.coefficients, 'constant')
        if ~constant(i)
            error('hetlearn:rls:socialPlm', ['beliefs.social.coefficients = ''constant'': the agents learn the constant of ' ...
                'the PLM, and the PLM of %s has none.'], tg{i});
        end
        f = 1;
    end
    k = numel(f);
    M = R.(tg{i})(f, f);
    M = (M + M')/2;
    if strcmp(o.coefficients, 'constant')
        M = 1;                                     % with the other coefficients fixed: the mean of y - (their part)
    end
    s = sqrt(diag(M));
    if any(~isfinite(M(:))) || any(~(s > 0)) || rcond(M./(s*s')) < 1e-12
        error('hetlearn:rls:socialMoments', ['Social learning: the regressors of the PLM of %s are linearly dependent at the ' ...
            'moments of the initial beliefs.'], tg{i});
    end
    if ~(isfinite(news(i)) && news(i) > 0)
        error('hetlearn:rls:socialNews', ['Social learning: the size of the news about %s must be positive; it is %g (the ' ...
            'forecast errors at the initial beliefs have no variation, or beliefs.social.size is not positive).'], tg{i}, news(i));
    end
    P.free{i} = f;
    P.r{i} = M*b(f);
    P.M{i} = M;
    P.L{i} = news(i)/sqrt(k)*inv(chol(M, 'lower'))';
    P.V{i} = calm_spread(k)*o.probability*(P.L{i}*P.L{i}');
    if isfinite(o.agents)
        x = sqrt(calm_spread(k)*o.probability)*P.L{i}*randn(stream(P, i), k, o.agents);
        P.pop{i} = b(f) + x - mean(x, 2);
        P.V{i} = spread(P.pop{i});
    end
end
V = matrices(P, phi);
end


function q = calm_spread(k)
% variance of the beliefs after copying over the variance of one quarter's news, when the average belief is the best one:
% copying takes away the share c of the variance in every direction
c = 2/(k*sqrt(pi))*exp(gammaln((k + 1)/2) - gammaln(k/2));
q = (1 - c)/c;
end


% =========================================================================
function [phi, P, V] = step(P, phi, Z, Y)
o = P.o;
P.n = P.n + 1;
for i = 1:numel(P.targets)
    z = Z{i}(:);
    y = Y(i);
    if ~all(isfinite([z; y]))
        continue
    end
    th = phi.(P.targets{i})(:);
    f = P.free{i};
    rest = true(numel(th), 1);
    rest(f) = false;
    M = o.memory*P.M{i} + (1 - o.memory)*(z(f)*z(f)');
    r = o.memory*P.r{i} + (1 - o.memory)*z(f)*(y - sum(th(rest).*z(rest)));
    if isinf(o.agents)
        [th(f), P.V{i}] = many(th(f), P.V{i} + o.probability*(P.L{i}*P.L{i}'), r, M);
    else
        P.pop{i} = meet(news(P.pop{i}, P, i), r, M, P, i);
        th(f) = mean(P.pop{i}, 2);
        P.V{i} = spread(P.pop{i});
    end
    P.r{i} = r;
    P.M{i} = M;
    phi.(P.targets{i}) = th;
end
V = matrices(P, phi);
end


function X = news(X, P, i)
rs = stream(P, i);
[k, N] = size(X);
hit = rand(rs, 1, N) < P.o.probability;
X = X + hit.*(P.L{i}*randn(rs, k, N));
end


function X = meet(X, r, M, P, i)
% random pairs; both agents of a pair leave with the coefficients that have the smaller loss (the first agent's in a tie).
% Loss x'M x - 2 r'x, up to a constant, in deviations from the average belief
rs = stream(P, i);
rs.Substream = rs.Substream + 2^30;                % numbers apart from those of the news
N = size(X, 2);
p = randperm(rs, N);
a = p(1:N/2);
c = p(N/2+1:end);
m = mean(X, 2);
D = X - m;
loss = sum(D.*(M*D), 1) + 2*(M*m - r)'*D;
w = X(:, a);
other = loss(c) < loss(a);
w(:, other) = X(:, c(other));
X(:, a) = w;
X(:, c) = w;
end


function rs = stream(P, i)
rs = RandStream('Threefry', 'Seed', P.o.seed);
rs.Substream = P.n*2^12 + P.offset + i;
end


function V = spread(X)
D = X - mean(X, 2);
V = D*D'/size(X, 2);
end


function [m, V] = many(m, V, r, M)
% Average and covariance matrix of the more accurate one of two independent draws from N(m, V), loss (x - b)' M (x - b) with r = M b.
% With V = C C', K = C'M C = Q diag(a) Q' and y = sqrt(2) Q'C'(M m - r) the better draw has the average m - C Q e/sqrt(pi) and the
% covariance matrix C Q (I - H/sqrt(2 pi) - e e'/pi) Q'C', where e = E[x/|x|] and H = E[u x' + x u']/|x| for x = y + diag(a) u and a
% standard normal vector u. Because 1/|x| = 2/sqrt(pi) times the integral of exp(-t^2 x'x) over t > 0, both are integrals over t alone,
% computed by the trapezoidal rule after the substitution t = c sinh(z). For one coefficient they have a closed form.
k = numel(m);
if k == 1
    if M == 0
        return                                     % no information: all beliefs are equally good
    end
    s = sqrt(V);
    d = (m - r/M)/s;
    e = erf(d);
    m = m - s*e/sqrt(pi);
    V = V*(1 - (2*exp(-d^2) + e^2)/pi);
    return
end
C = chol(V, 'lower');
K = C'*M*C;
[Q, a] = eig((K + K')/2, 'vector');
a = max(a, 0);
top = max(a);
if top == 0
    return
end
y = sqrt(2)*(Q'*(C'*(M*m - r)));
on = a > 1e-14*k*top;
c = 1/sqrt(2*(top^2 + y'*y));
last = 10^(15/(nnz(on) + 1))/min(a(on));           % beyond this t the integrals have less than 1e-15 left
h = 0.2;
z = h*(0:ceil(asinh(last/c)/h));
t2 = (c*sinh(z)).^2;
p = 1./(1 + 2*a.^2*t2);                            % one row per direction, one column per point
w = 2/sqrt(pi)*h*c*cosh(z).*sqrt(prod(p, 1)).*exp(-t2.*((y.^2)'*p));
w(1) = w(1)/2;
A = p*w';
e = y.*A;
H = diag(2*a.*A) - (a + a').*(y*y').*((p.*(2*t2.*w))*p');
F = C*Q;
m = m - F*e/sqrt(pi);
V = F*(eye(k) - H/sqrt(2*pi) - e*e'/pi)*F';
V = (V + V')/2;
end


% =========================================================================
function V = matrices(P, phi)
V = struct();
for i = 1:numel(P.targets)
    A = zeros(numel(phi.(P.targets{i})));
    A(P.free{i}, P.free{i}) = P.V{i};
    V.(P.targets{i}) = A;
end
end


function P = keep(P, before, tg)
for i = find(ismember(P.targets, tg))
    for f = {'r', 'M', 'V', 'pop'}
        P.(f{1}){i} = before.(f{1}){i};
    end
end
end
