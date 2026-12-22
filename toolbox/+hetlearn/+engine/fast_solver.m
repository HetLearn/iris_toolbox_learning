function varargout = fast_solver(cmd, varargin)
%FAST_SOLVER  First-order solution of a linear model for many values of its belief and share parameters.
%
%   [F, why]    = hetlearn.engine.fast_solver('setup', m, names)
%   [F, ok]     = hetlearn.engine.fast_solver('values', F, m)
%   [ss, ok]    = hetlearn.engine.fast_solver('solve', F, pv)
%
%   The likelihood of hetlearn.estimate solves the actual law of motion once per
%   quarter for every parameter vector. From one quarter to the next only the
%   beliefs and the shares change, and they enter a few entries of the model's
%   linear system. This function finds those entries once, eliminates the rest of
%   the static part once per parameter vector, and solves what is left in every
%   quarter. The solution is the one of IRIS (solve and sspace(m, 'triangular',
%   false)) to rounding. hetlearn.engine.facility uses it when ctx.fast is set and
%   goes back to IRIS whenever ok is false, so the verdict that a model has no
%   unique stable solution is always the one of IRIS.
%
%   'setup'  (once per model file)
%     m      solved IRIS model (linear)
%     names  cellstr of the parameters that change from quarter to quarter, in
%            the order of pv (hetlearn.engine.facility('params', ...))
%     F      solver, [] if the model does not qualify; why  the reason, as text
%   'values' (once per vector of model parameters)
%     m      the model with its new parameter values
%     F      solver for these values; ok false if the changing entries are not
%            the ones found by 'setup', or change in another way
%   'solve'  (every quarter)
%     pv     column, values of names
%     ss     state space in the format of hetlearn.engine.step('build', m), with
%            .direct = true; ok false without a unique stable solution or with a
%            singular step
%
%   System. IRIS writes a linear model as
%       A [f_{t+1}; b_t] + B [f_t; b_{t-1}] + C + D e_t = 0,   F y_t + G b_t + H + J e_t = 0
%   (f_{t+1} in expectation; b predetermined). Every entry of A, B and C is a
%   polynomial in pv of degree 2 or less: a PLM forecast made with data up to t-1 is
%   the product of two coefficients, an aggregate forecast a share times a
%   forecast. 'setup' finds the coefficients from systems at shifted values of pv
%   and compares the polynomials with the system at three other points; 'values'
%   takes the other entries from the system at one point and compares every entry
%   at a second one. Polynomials change with the model's parameters only when an
%   estimated option multiplies a forecast (expectations.transforms); then
%   hetlearn.estimation.likelihood calls 'setup' again at the new values.
%
%   Static variables (columns of A that are zero) are eliminated by QR: in
%   'values' those that the constant rows determine, in 'solve' the others. The
%   remaining pencil A w_t + B w_{t-1} is solved by the ordered generalized Schur
%   decomposition (Klein, 2000, Journal of Economic Dynamics and Control 24(10)).
%   A root is stable if its modulus is at most 1 + eps^(5/9), IRIS's tolerance;
%   the solution is unique if there are as many stable roots as predetermined
%   variables. Without forward-looking variables in the remaining pencil the
%   solution is b_t = -A^{-1}(B b_{t-1} + C + D e_t), accepted if every root is
%   stable.
%
%   See also hetlearn.engine.solve_model, hetlearn.engine.facility,
%   hetlearn.engine.kalman_history.

switch cmd
    case 'solve'
        [varargout{1:2}] = solve_at(varargin{:});
    case 'values'
        [varargout{1:2}] = new_values(varargin{:});
    case 'setup'
        [varargout{1:2}] = set_up(varargin{:});
    otherwise
        error('hetlearn:engine:fastSolver', 'Unknown call hetlearn.engine.fast_solver(''%s'', ...).', cmd);
end
end


% =========================================================================
function [F, why] = set_up(m, names)
F = [];
why = '';
names = reshape(cellstr(names), 1, []);
np = numel(names);
sol = hetlearn.engine.step('build', m);
nm = sol.names;
[S0, list, nF] = linear_system(m);
n = size(S0.A, 2);
if size(S0.A, 1) ~= n
    why = sprintf('%d equations for %d elements of the transition vector', size(S0.A, 1), n);
    return
end
nb = n - nF;
ne = size(S0.D, 2);
if nb ~= nm.nb || ne ~= numel(nm.e_names)
    why = 'the system and the solution have different states or shocks';
    return
end

% ---- names: the solution vector [f_t (some); b_t] in terms of the system's columns ------------
[sb, ss] = split_names(list{2});
if isempty(sb)
    why = 'elements of the transition vector that cannot be read';
    return
end
keep = zeros(1, nm.nf);
for i = 1:nm.nf                            % forward-looking elements: the B-side date is one period earlier
    j = find(strcmp(sb(1:nF), nm.x_names{i}) & ss(1:nF) - 1 == -nm.x_lags(i), 1);
    if isempty(j)
        why = sprintf('%s is not in the system''s transition vector', nm.x_names{i});
        return
    end
    keep(i) = j;
end
for i = 1:nb
    if ~strcmp(sb{nF + i}, nm.xb_names{i}) || ss(nF + i) ~= -nm.xb_lags(i)
        why = 'the order of the predetermined variables differs between the system and the solution';
        return
    end
end

% ---- entries of [A B C D] that depend on names, as polynomials of degree 2 -----------------------
pick = @(S) [S.A(:); S.B(:); S.C(:); S.D(:)];
at = @(v) pick(linear_system(set_values(m, names, v)));
rs = RandStream('mt19937ar', 'Seed', 1);
r = 0.3 + 0.4*rand(rs, np, 1);
h = 0.5;
s0 = at(r);
K = numel(s0);
tol = 1e-12;
sp = zeros(K, np);
sm = zeros(K, np);
for i = 1:np
    v = r;
    v(i) = r(i) + h;
    sp(:, i) = at(v);
    v(i) = r(i) - h;
    sm(:, i) = at(v);
end
moves = abs(sp - s0) > tol | abs(sm - s0) > tol;
E = find(any(moves, 2));
sp = sp(E, :);
sm = sm(E, :);
mv = moves(E, :);
b2 = (sp - 2*s0(E) + sm)/(2*h^2);          % coefficients of pv_i^2
g = (sp - sm)/(2*h);                       % derivatives at r
q1 = zeros(1, 0);
q2 = zeros(1, 0);
Q = zeros(numel(E), 0);
for i = 1:np
    for j = i+1:np
        if ~any(mv(:, i) & mv(:, j))
            continue
        end
        v = r;
        v([i j]) = r([i j]) + h;
        s = at(v);
        c = (s(E) - sp(:, i) - sp(:, j) + s0(E))/h^2;
        if any(abs(c) > tol)
            q1(end+1) = i; %#ok<AGROW>
            q2(end+1) = j; %#ok<AGROW>
            Q(:, end+1) = clean(c); %#ok<AGROW>
        end
    end
end
for i = 1:np
    if any(abs(b2(:, i)) > tol)
        q1(end+1) = i; %#ok<AGROW>
        q2(end+1) = i; %#ok<AGROW>
        Q(:, end+1) = clean(b2(:, i)); %#ok<AGROW>
    end
end
L = g;
for q = 1:numel(q1)
    L(:, q1(q)) = L(:, q1(q)) - Q(:, q)*r(q2(q));
    L(:, q2(q)) = L(:, q2(q)) - Q(:, q)*r(q1(q));
end
L = clean(L);
F = struct();
F.names = names;
F.nm = nm;
F.n = n;
F.nF = nF;
F.nb = nb;
F.ne = ne;
F.keep = keep;
F.E = E;
F.L = L;
F.Q = Q;
F.q1 = q1;
F.q2 = q2;
F.k0 = zeros(numel(E), 1);
F.k0 = clean(s0(E) - poly_at(F, r));
F.r = r;
for q = 1:3                                % other points: polynomials for E, no change elsewhere
    v = -0.6 + 1.7*rand(rs, np, 1);
    s = at(v);
    e = s0;
    e(E) = poly_at(F, v);
    if max([0; abs(s - e)]) > 1e-11
        F = [];
        why = 'an entry of the system is not a polynomial of degree 2 in the beliefs and shares';
        return
    end
end
F.r2 = v;                                  % where 'values' compares every entry

% ---- where the entries go -------------------------------------------------------------------------
nA = n*n;
if any(E > 2*nA + n)
    F = [];
    why = 'the loadings on the shocks depend on beliefs or shares';
    return
end
isA = E <= nA;
isB = E > nA & E <= 2*nA;
isC = E > 2*nA;
[ra, ca] = ind2sub([n n], E(isA));
[rb, cb] = ind2sub([n n], E(isB) - nA);
rc = E(isC) - 2*nA;
V = unique([ra(:); rb(:); rc(:)])';        % rows that depend on beliefs or shares
stat = false(1, n);
A0 = S0.A;
Ar = reshape(s0(1:nA), n, n);
stat(1:nF) = ~any(A0(:, 1:nF), 1) & ~any(Ar(:, 1:nF), 1);
stat(unique(ca)) = false;
F.V = V;
F.U = setdiff(1:n, V);
F.S = find(stat);                          % static variables
F.N = find(~stat);                         % the rest: forward-looking, then predetermined
nN = numel(F.N);
F.nFr = nnz(F.N <= nF);
[~, rowV] = ismember(1:n, V);
[~, colN] = ismember(1:n, F.N);
[~, colS] = ismember(1:n, F.S);
nV = numel(V);
% wide block of the rows V: [A(V, N), B(V, N), C(V), D(V, :)]; static columns of B apart
jA = find(isA);
jB = find(isB);
jC = find(isC);
inS = colS(cb) > 0;
wi = [sub2ind([nV, 2*nN + 1 + ne], col(rowV(ra)), col(colN(ca))); ...
    sub2ind([nV, 2*nN + 1 + ne], col(rowV(rb(~inS))), nN + col(colN(cb(~inS)))); ...
    sub2ind([nV, 2*nN + 1 + ne], col(rowV(rc)), (2*nN + 1)*ones(numel(rc), 1))];
F.wi = wi;
F.wj = [jA(:); jB(~inS(:)); jC(:)];
F.si = sub2ind([nV, max(1, numel(F.S))], col(rowV(rb(inS))), col(colS(cb(inS))));
F.sj = col(jB(inS(:)));

% ---- the solution at the model's own values must be the one of IRIS ------------------------------------
[F, ok] = new_values(F, m);
if ok
    pv = NaN(np, 1);
    P = get(m, 'parameters');
    for i = 1:np
        pv(i) = P.(names{i});
    end
    [s, ok] = solve_at(F, pv);
end
if ~ok
    F = [];
    why = 'no solution at the values of the model';
    return
end
d = 0;
for x = {'T', 'R', 'K', 'Z', 'H', 'D'}
    a = s.(x{1});
    b = sol.(x{1});
    d = max([d; abs(a(:) - b(:))/max([1; abs(b(:))])]);
end
if ~(d < 1e-8)
    F = [];
    why = sprintf('the solution differs from the one of IRIS by %.2g', d);
end
end


function [F, ok] = new_values(F, m)
% System at a point: every entry outside E. At a second point every entry of the system is compared with what F
% has for it. Then the static variables that the constant rows determine are eliminated.
ok = false;
S = linear_system(set_values(m, F.names, F.r));
n = F.n;
s = [S.A(:); S.B(:); S.C(:); S.D(:)];
S2 = linear_system(set_values(m, F.names, F.r2));
s2 = [S2.A(:); S2.B(:); S2.C(:); S2.D(:)];
if any(~isfinite([s; s2])) || any(any(S.A(:, F.S)))
    return
end
s(F.E) = poly_at(F, F.r2);
if max(abs(s2 - s)) > 1e-11
    return
end
W = [S.A(:, F.N), S.B(:, F.N), S.C, S.D];
BS = S.B(:, F.S);
F.WV = W(F.V, :);
F.BV = BS(F.V, :);
nS = numel(F.S);
U = F.U;
rho = 0;
piv = 1:nS;
if nS > 0 && ~isempty(U)
    [Q, R, piv] = qr(BS(U, :), 'vector');
    dg = pivots(R);
    if dg(1) > 0
        rho = nnz(dg > 1e-10*dg(1));
    end
end
F.S1 = piv(1:rho);                         % determined by the constant rows
F.S2 = piv(rho+1:end);                     % determined by the rows with beliefs and shares
if rho > 0
    QW = Q'*W(U, :);
    R11 = R(1:rho, 1:rho);
    F.M12 = R11 \ R(1:rho, rho+1:end);
    F.WM = R11 \ QW(1:rho, :);
    F.WU = QW(rho+1:end, :);
else
    F.M12 = zeros(0, nS);
    F.WM = zeros(0, size(W, 2));
    F.WU = W(U, :);
end
n2 = numel(F.S2);
if size(F.WU, 1) + numel(F.V) - n2 ~= numel(F.N) || numel(F.V) < n2
    return
end
% measurement equations: y = Z b + H e + D
Fi = -inv(S.F);
if any(~isfinite(Fi(:)))
    return
end
F.Z = Fi*S.G;
F.D = Fi*S.H;
F.H = Fi*S.J;
ok = n == numel(F.N) + nS;
end


% =========================================================================
function [ss, ok] = solve_at(F, pv)
ok = false;
ss = [];
WV = F.WV;
BV = F.BV;
if ~isempty(F.E)
    e = F.k0 + F.L*pv;
    if ~isempty(F.q1)
        e = e + F.Q*(pv(F.q1).*pv(F.q2));
    end
    WV(F.wi) = e(F.wj);
    BV(F.si) = e(F.sj);
end
nN = numel(F.N);
nb = F.nb;
nf = F.nFr;
ne = F.ne;
n2 = numel(F.S2);
B1 = BV(:, F.S1);
if ~isempty(F.S1)
    WV = WV - B1*F.WM;
end
if n2 > 0
    [Q, R] = qr(BV(:, F.S2) - B1*F.M12);
    dg = pivots(R);
    if min(dg) <= 1e-12*max(dg)
        return
    end
    WV = Q'*WV;
    W2 = WV(1:n2, :);
    R2 = R(1:n2, :);
    W = [F.WU; WV(n2+1:end, :)];
else
    W = [F.WU; WV];
end
A = W(:, 1:nN);
B = W(:, nN+1:2*nN);
CD = W(:, 2*nN+1:end);
tol = 1.8189894035458565e-09;              % eps^(5/9), the tolerance of IRIS for unit roots
if nf == 0
    X = -(A \ [B, CD]);
    if any(~isfinite(X(:))) || any(abs(eig(X(:, 1:nb))) > 1 + tol)
        return
    end
    b = X;
    f = zeros(0, nb + 1 + ne);
else
    [SS, TT, Q, Z] = qz(A, B, 'real');
    mu = abs(ordeig(SS, TT));              % A v = mu B v, so a root of the model is -1/mu
    low = mu > 1 - tol;
    if nnz(low) ~= nb
        return
    end
    [SS, TT, Q, Z] = ordqz(SS, TT, Q, Z, low);
    i1 = 1:nb;
    i2 = nb+1:nN;
    Z11 = Z(1:nf, i1);
    Z12 = Z(1:nf, i2);
    Z21 = Z(nf+1:end, i1);
    Z22 = Z(nf+1:end, i2);
    if rcond(Z21) < 1e-14
        return
    end
    QC = Q*CD;
    C1 = QC(i1, 1);
    C2 = QC(i2, 1);
    D1 = QC(i1, 2:end);
    D2 = QC(i2, 2:end);
    S11 = SS(i1, i1);
    S12 = SS(i1, i2);
    S22 = SS(i2, i2);
    T11 = TT(i1, i1);
    T12 = TT(i1, i2);
    T22 = TT(i2, i2);
    % rotated vectors: [s; u] = Z'[f_t; b_{t-1}] before the period, [s+; u+] = Z'[f_{t+1}; b_t] after it;
    % the unstable part is u = uk + ur e_t with u+ = uk (no expected shocks)
    uk = -(S22 + T22) \ C2;
    ur = -T22 \ D2;
    G = Z21 \ Z22;
    IZ = Z21 \ eye(nb);
    st = IZ;                               % s = Z21^{-1}(b_{t-1} - Z22 u)
    sk = -G*uk;
    sr = -G*ur;
    f = [Z11*st, Z11*sk + Z12*uk, Z11*sr + Z12*ur];
    rhs = [T11*st, T11*sk + T12*uk + C1 + S12*uk, T11*sr + T12*ur + D1];
    sp = -(S11 \ rhs);
    b = Z21*sp;
    b(:, nb+1) = b(:, nb+1) + Z22*uk;
end
if any(~isfinite(b(:))) || any(~isfinite(f(:)))
    return
end

% ---- static variables --------------------------------------------------------------------------
nc = nb + 1 + ne;
x = zeros(F.nF, nc);
if nf > 0
    x(F.N(1:nf), :) = f;
end
if ~isempty(F.S)
    fp = zeros(0, nc);
    if nf > 0
        fp = f(:, 1:nb)*b;                 % f_{t+1} = f(b_t) in expectation
        fp(:, nb+1) = fp(:, nb+1) + f(:, nb+1);
    end
    w1 = [fp; b];
    w0 = [f; eye(nb), zeros(nb, 1 + ne)];
    if n2 > 0
        z2 = -(R2 \ (W2(:, 1:nN)*w1 + W2(:, nN+1:2*nN)*w0 + [zeros(n2, nb), W2(:, 2*nN+1:end)]));
        x(F.S(F.S2), :) = z2;
    end
    if ~isempty(F.S1)
        z1 = -(F.WM(:, 1:nN)*w1 + F.WM(:, nN+1:2*nN)*w0 + [zeros(numel(F.S1), nb), F.WM(:, 2*nN+1:end)]);
        if n2 > 0
            z1 = z1 - F.M12*z2;
        end
        x(F.S(F.S1), :) = z1;
    end
    if any(~isfinite(x(:)))
        return
    end
end
X = [x(F.keep, :); b];
ss = struct('T', X(:, 1:nb), 'R', X(:, nb+2:end), 'K', X(:, nb+1), 'Z', F.Z, 'H', F.H, 'D', F.D, ...
    'names', F.nm, 'Rb', b(:, nb+2:end), 'direct', true);
ok = true;
end


function e = poly_at(F, pv)
e = F.k0 + F.L*pv;
if ~isempty(F.q1)
    e = e + F.Q*(pv(F.q1).*pv(F.q2));
end
end


function d = pivots(R)
% absolute values on the main diagonal (diag of a one-column matrix would build a matrix from it)
k = size(R, 1);
d = abs(R(1:k+1:k*min(k, size(R, 2))));
end


function c = clean(c)
% differences of numbers near 1 carry rounding errors of 1e-16: coefficients that are whole numbers to
% 1e-13 are written as such
w = round(c);
near = abs(c - w) < 1e-13;
c(near) = w(near);
end


function v = col(v)
v = v(:);
end


function [S, list, nF] = linear_system(m)
S = struct();
[S.A, S.B, S.C, S.D, S.F, S.G, S.H, S.J, list, nF] = system(m, 'MatrixFormat', 'plain', 'Normalize', false);
end


function m = set_values(m, names, v)
if ~isempty(names)
    m = assign(m, names, reshape(v, 1, []));
end
end


function [b, s] = split_names(c)
% 'x' -> {'x', 0}, 'x{-2}' -> {'x', -2}, 'x{+1}' or 'x{1}' -> {'x', 1}
c = reshape(cellstr(c), 1, []);
b = cell(1, numel(c));
s = zeros(1, numel(c));
for i = 1:numel(c)
    t = regexp(c{i}, '^([A-Za-z]\w*)(\{[+-]?\d+\})?$', 'tokens', 'once');
    if isempty(t)
        b = {};
        return
    end
    b{i} = t{1};
    if numel(t) > 1 && ~isempty(t{2})
        s(i) = str2double(t{2}(2:end-1));
    end
end
end
