function varargout = kf(cmd, varargin)
%KF  Kalman-filter learning: beliefs about the PLM coefficients as an unobserved, slowly changing state.
%
%   [K, R]      = hetlearn.rls.kf('start', phi, targets, mom, opts)
%   [phi, K, R] = hetlearn.rls.kf('step', K, phi, Z, Y)
%
%   Slobodyan and Wouters (2012, American Economic Journal: Macroeconomics 4(2)). The agents believe that
%   the coefficients of their PLMs move around their initial values: with all equations of the
%   type stacked, y_t = X_t beta_t + u_t and
%       beta_{t+1} - beta_0 = rho (beta_t - beta_0) + v_{t+1},    Var(u) = Sigma,  Var(v) = V.
%   After the data of quarter t are known,
%       F      = X_t P_t X_t' + Sigma,   G = P_t X_t' F^{-1}
%       b      = beta_t + G (y_t - X_t beta_t)
%       P      = P_t - G X_t P_t
%       beta_{t+1} = beta_0 + rho (b - beta_0),   P_{t+1} = rho^2 P + V,
%   and beta_{t+1} is used in the forecasts of the next quarter. The gain of the filter depends on the data of
%   the quarter; gain.rule is not used.
%
%   'start'  the state of the filter from the initial beliefs
%     phi    struct by target: the initial beliefs beta_0
%     targets  cellstr: the fields of phi that belong to the type, in the order of its PLM system
%     mom    joint moments of the regressors and targets of all equations
%            (hetlearn.init.joint_moments), of the economy or sample the beliefs come from
%     opts   beliefs.kf: .rho, .sigma_v, .sigma_0, .errors
%     With Sigma the covariance matrix of the errors that beta_0 makes at these moments and
%     W = E[X' Sigma^{-1} X] the information in one quarter of data,
%         P_1 = sigma_0 W^{-1},   V = sigma_v W^{-1}.
%     errors = 'separate' sets the covariances in Sigma to zero: every equation is then filtered on its own.
%     sigma_v = g^2 with rho = 1 corresponds to a constant gain g (Sargent and Williams 2005).
%   'step'   one quarter
%     phi    struct by target: the beliefs in force; Z, Y  regressors (cell) and targets by equation; an
%            equation with missing data adds no information
%
%   State K: .targets, .ix (rows of every equation in the stacked vector), .bar (beta_0), .rho, .V,
%   .Sigma, .P. R: struct by target, the block of P that belongs to the equation (in the records:
%   the variances of the coefficients).
%
%   See also hetlearn.rls.update, hetlearn.rls.sac, hetlearn.engine.update_learning.

switch cmd
    case 'start'
        [varargout{1:2}] = start(varargin{:});
    case 'step'
        [varargout{1:3}] = step(varargin{:});
    otherwise
        error('hetlearn:rls:call', 'Unknown call hetlearn.rls.kf(''%s'', ...).', cmd);
end
end


% =========================================================================
function [K, R] = start(phi, tg, mom, o)
tg = reshape(tg, 1, []);
n = numel(tg);
ix = mom.ix;
b = cell2mat(cellfun(@(t) phi.(t)(:), reshape(tg, [], 1), 'UniformOutput', false));
C = zeros(n);                              % E[u u'] at beta_0
for i = 1:n
    for j = 1:n
        bi = b(ix{i});
        bj = b(ix{j});
        C(i, j) = mom.yy(i, j) - bi'*mom.zy(ix{i}, j) - bj'*mom.zy(ix{j}, i) + bi'*mom.zz(ix{i}, ix{j})*bj;
    end
end
C = (C + C')/2;
if strcmp(o.errors, 'separate')
    C = diag(diag(C));
end
s = sqrt(diag(C));
if any(~isfinite(C(:))) || any(~(diag(C) > 0)) || rcond(C./(s*s')) < 1e-10
    error('hetlearn:rls:kfErrors', ['Kalman-filter learning: the forecast errors of the learned variables (%s) are ' ...
        'linearly dependent at the initial beliefs (the model has too few shocks for this many learned variables). ' ...
        'beliefs.kf.errors = ''separate'' treats every equation on its own.'], strjoin(tg, ', '));
end
Ci = inv(C);
W = zeros(numel(b));
for i = 1:n
    for j = 1:n
        W(ix{i}, ix{j}) = Ci(i, j)*mom.zz(ix{i}, ix{j});
    end
end
d = 1./sqrt(diag(W));
if any(~isfinite(d)) || rcond((d*d').*W) < 1e-12
    error('hetlearn:rls:kfMoments', ['Kalman-filter learning: the regressors of the PLMs of %s are linearly dependent ' ...
        'at the moments of the initial beliefs.'], strjoin(tg, ', '));
end
Wi = (d*d').*inv((d*d').*W);
Wi = (Wi + Wi')/2;
K = struct('targets', {tg}, 'ix', {ix}, 'bar', b, 'rho', o.rho, 'V', o.sigma_v*Wi, 'Sigma', C, 'P', o.sigma_0*Wi);
R = blocks(K);
end


function [phi, K, R] = step(K, phi, Z, Y)
n = numel(K.targets);
b = K.bar;
X = zeros(n, numel(b));
ok = false(1, n);
for i = 1:n
    b(K.ix{i}) = phi.(K.targets{i});
    ok(i) = all(isfinite([Z{i}(:); Y(i)]));
    if ok(i)
        X(i, K.ix{i}) = Z{i};
    end
end
P = K.P;
if any(ok)
    X = X(ok, :);
    PX = P*X';
    G = PX/(X*PX + K.Sigma(ok, ok));
    v = reshape(Y(ok), [], 1) - X*b;
    b = b + G*v;
    P = P - G*PX';
end
b = K.bar + K.rho*(b - K.bar);
P = K.rho^2*P + K.V;
K.P = (P + P')/2;
for i = 1:n
    phi.(K.targets{i}) = b(K.ix{i});
end
R = blocks(K);
end


function R = blocks(K)
R = struct();
for i = 1:numel(K.targets)
    R.(K.targets{i}) = K.P(K.ix{i}, K.ix{i});
end
end
