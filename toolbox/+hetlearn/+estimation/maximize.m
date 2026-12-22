function R = maximize(f, x0, lower, upper, scale, varargin)
%MAXIMIZE  Maximum of a function that may be undefined or jump: quasi-Newton search and a check of the neighborhood.
%
%   R = hetlearn.estimation.maximize(f, x0, lower, upper, scale)
%   R = hetlearn.estimation.maximize(..., 'max_iter', 300, 'tol', 1e-5, ...
%           'print', false, 'file', '', 'key', '')
%
%   Inputs
%     f       [v, sig] = f(x): the value, -Inf where the function is not defined,
%             and a text that changes where the function jumps (the quarters in
%             which the projection facility acted; '' for a smooth function)
%     x0      column, start values strictly between the bounds, f(x0) finite
%     lower, upper  columns, bounds (-Inf, Inf = none)
%     scale   column, the size of a large change of each parameter
%   Options
%     'max_iter'  iterations
%     'tol'       the search ends when an iteration, and the one that the
%                 quadratic approximation predicts, improve f by less than this
%                 (next to a jump by less than 0.001, if that is larger)
%     'print'     one line per iteration
%     'file'      file with the state of the search, written after each iteration
%                 and read at the start if it holds the same 'key'; '' = none. A
%                 search that has ended goes on when 'max_iter' is larger now, if
%                 that was what stopped it, or 'tol' smaller
%
%   Output R
%     .x, .value, .signature   the best point
%     .converged   true: the search ended by 'tol' and no neighbor is better
%     .reason      how it ended, as text
%     .iterations, .n_eval, .runtime_s
%     .trace       rows [value, evaluations] by iteration
%     .gradient    derivatives of f with respect to x at .x
%     .check       largest change of f among the neighbors of .x (negative at a
%                  maximum), and .n_neighbors
%
%   Method. The search runs in unbounded coordinates (hetlearn.estimation.bounds)
%   measured in units of scale, so it never leaves the bounds. Derivatives are
%   central differences over a thousandth of a unit; where sig differs between the
%   two sides the step is made smaller, and if that does not help the side with
%   the signature of the center is used alone. The inverse Hessian starts from the
%   second derivatives of the same differences and is updated by the BFGS formula.
%   Steps are halved, or interpolated, until f rises.
%
%   A gradient method can stop at a jump far from a maximum, or creep along it in
%   tiny steps. Two devices deal with that. When a jump cuts a step short, the
%   plane that touches the jump is found from the distances to it at neighboring
%   points, and the next step is the best one within that plane. And the
%   points at a tenth, a half and one and a half approximate standard deviations on
%   both sides of every coordinate are tried when steps are cut short repeatedly
%   and before the search ends: it goes on from the best of them if it is better,
%   and ends otherwise.
%
%   See also hetlearn.estimate, hetlearn.estimation.hessian.

ip = inputParser;
ip.addParameter('max_iter', 300);
ip.addParameter('tol', 1e-5);
ip.addParameter('print', false);
ip.addParameter('file', '');
ip.addParameter('key', '');
ip.parse(varargin{:});
o = ip.Results;
tolj = max(o.tol, 1e-3);                   % next to a jump: every step costs many evaluations and none is quadratic
tic0 = tic;
n = numel(x0);
A = struct('f', f, 'lower', lower(:), 'upper', upper(:), 'n', n);
st = [];
if ~isempty(o.file) && exist(o.file, 'file') == 2
    L = load(o.file);
    if isfield(L, 'st') && strcmp(L.st.key, o.key)
        st = L.st;                         % continue an interrupted search, or one with other settings now
        if st.done && (startsWith(st.reason, 'stopped after') && st.k < o.max_iter || o.tol < st.tol)
            st.done = false;
        end
        if ~st.done
            st.tol = o.tol;
        end
    end
end
if isempty(st)
    u0 = hetlearn.estimation.bounds('free', x0(:), A.lower, A.upper);
    w = scale(:)./hetlearn.estimation.bounds('slope', u0, A.lower, A.upper);
    b = isfinite(A.lower) | isfinite(A.upper);
    w(b) = min(w(b), 2);                   % close to a bound the slope is small
    st = struct('key', o.key, 'tol', o.tol, 'u0', u0, 'w', w, 'z', zeros(n, 1), 'v', NaN, 's', '', 'g', [], 'd2', [], 'H', [], ...
        'fresh', true, 'k', 0, 'n_eval', 0, 'trace', zeros(0, 2), 'cuts', 0, 'normal', [], 'rounds', 0, ...
        'time', 0, 'done', false, 'reason', '', 'check', NaN, 'n_neighbors', 0);
    [v, s, st] = value(A, st, st.z);
    if ~isfinite(v)
        error('hetlearn:estimation:maximize', 'The function has no value at the start point.');
    end
    st.v = v;
    st.s = s;
    st = derivatives(A, st);
    st.H = start_matrix(st.d2);
end
while ~st.done
    if st.k >= o.max_iter
        st.done = true;
        st.reason = sprintf('stopped after %d iterations (estimation.mode.max_iter)', st.k);
        break
    end
    st.k = st.k + 1;
    v0 = st.v;
    [z, v, s, cut, st] = line_search(A, st);
    moved = v > v0;
    if moved
        dz = z - st.z;
        g0 = st.g;
        st.z = z;
        st.v = v;
        st.s = s;
        st = derivatives(A, st);
        if ~cut || max(abs(dz)) > 1e-3     % the gradient does not change measurably over a tiny step
            st.H = bfgs(st.H, dz, g0 - st.g);
        end
    end
    slid = false;
    if cut
        st.cuts = st.cuts + 1;
        [slid, st] = tangent_step(A, st, tolj);
    else
        st.cuts = 0;
    end
    st.trace(end+1, :) = [st.v, st.n_eval];
    if o.print
        fprintf('    iteration %3d: %.6f (+%.2g), %d evaluations, %.0f s\n', st.k, st.v, st.v - v0, st.n_eval, ...
            st.time + toc(tic0));
    end
    gain = st.g'*st.H*st.g/2;              % what the quadratic approximation still promises (not at a jump)
    rising = slid || cut && st.v - v0 >= tolj || ~cut && moved && max(st.v - v0, gain) >= o.tol;
    if rising
        st.fresh = false;
    end
    if ~rising && ~st.fresh && (~moved || cut)
        st.H = start_matrix(st.d2);        % a direction that fails: forget the curvature first
        st.fresh = true;
    elseif ~rising || mod(st.cuts, 8) == 2
        [better, st] = neighbors(A, st, o.tol);
        if better
            st.rounds = st.rounds + 1;
            st = derivatives(A, st);
            st.H = start_matrix(st.d2);
            st.fresh = true;
            st.cuts = 0;
            st.normal = [];
        elseif ~rising
            st.done = true;
            st.reason = 'converged: no better point in the neighborhood';
        end
    end
    if ~st.done && st.rounds >= 50
        st.done = true;
        st.reason = 'stopped: better points turn up in the neighborhood again and again';
    end
    if ~isempty(o.file)
        s0 = st;
        s0.time = st.time + toc(tic0);
        hetlearn.util.save_mat(o.file, struct('st', s0));
    end
end
R = struct();
R.x = to_x(A, st, st.z);
R.value = st.v;
R.signature = st.s;
R.converged = startsWith(st.reason, 'converged');
R.reason = st.reason;
R.iterations = st.k;
R.n_eval = st.n_eval;
R.runtime_s = st.time + toc(tic0);
R.trace = st.trace;
u = st.u0 + st.w.*st.z;
R.gradient = st.g./(st.w.*hetlearn.estimation.bounds('slope', u, A.lower, A.upper));
R.check = st.check;
R.n_neighbors = st.n_neighbors;
end


% =========================================================================
function x = to_x(A, st, z)
x = hetlearn.estimation.bounds('value', st.u0 + st.w.*z, A.lower, A.upper);
end


function [v, s, st] = value(A, st, z)
[v, s] = A.f(to_x(A, st, z));
if ~isfinite(v)
    v = -Inf;
end
st.n_eval = st.n_eval + 1;
end


function st = derivatives(A, st)
% central differences at st.z (st.g, st.d2); the two sides must have the signature of the center
g = zeros(A.n, 1);
d2 = zeros(A.n, 1);
for i = 1:A.n
    h = 1e-3;
    for r = 1:3
        e = zeros(A.n, 1);
        e(i) = h;
        [vp, sp, st] = value(A, st, st.z + e);
        [vm, sm, st] = value(A, st, st.z - e);
        okp = isfinite(vp) && strcmp(sp, st.s);
        okm = isfinite(vm) && strcmp(sm, st.s);
        if okp && okm
            g(i) = (vp - vm)/(2*h);
            d2(i) = (vp - 2*st.v + vm)/h^2;
            break
        elseif r == 3                      % at a jump: the derivative of the side the center is on
            if okp
                g(i) = (vp - st.v)/h;
            elseif okm
                g(i) = (st.v - vm)/h;
            end
        end
        h = h/10;
    end
end
st.g = g;
st.d2 = d2;
end


function H = start_matrix(d2)
% inverse of the diagonal of the Hessian; a direction without curvature gets one unit
c = -d2;
c(~(c > 1)) = 1;
H = diag(1./c);
end


function H = bfgs(H, dz, y)
r = dz'*y;
if r <= 1e-10*norm(dz)*norm(y)
    return                                 % not concave along this step: keep the matrix
end
Hy = H*y;
H = H + (1 + y'*Hy/r)*(dz*dz')/r - (Hy*dz' + dz*Hy')/r;
H = (H + H')/2;
end


function [z, v, s, cut, st] = line_search(A, st)
% the best point found along the search direction; cut: a jump, or points without a value, allow only a step that
% is much shorter than the quadratic approximation expects
d = st.H*st.g;
slope = st.g'*d;
if ~(slope > 0)
    d = st.g./max(1, abs(st.d2));
    slope = st.g'*d;
end
big = max(abs(d));
if big > 2
    d = d*(2/big);
    slope = slope*(2/big);
end
z = st.z;
v = st.v;
s = st.s;
cut = false;
if ~(slope > 0)
    return
end
a = 1;
for k = 1:25
    [vk, sk, st] = value(A, st, st.z + a*d);
    if vk > st.v + 1e-4*a*slope
        z = st.z + a*d;
        v = vk;
        s = sk;
        break
    end
    cut = cut || ~isfinite(vk) || ~strcmp(sk, st.s);
    if isfinite(vk)
        q = slope*a^2/(2*(st.v + slope*a - vk));     % maximum of the parabola through the two values
        a = min(max(q, 0.1*a), 0.5*a);
    else
        a = 0.3*a;
    end
    if a*max(abs(d)) < 1e-9
        break
    end
end
if v > st.v && a == 1 && v - st.v > 0.6*slope        % still rising steeply: go further
    for k = 1:4
        a = 2*a;
        [vk, sk, st] = value(A, st, st.z + a*d);
        if ~(vk > v)
            break
        end
        z = st.z + a*d;
        v = vk;
        s = sk;
    end
end
cut = cut && v - st.v < 0.05*slope;
end


function [better, st] = tangent_step(A, st, tol)
% The step to the maximum of the quadratic approximation over the plane that touches the jump. The direction of the
% plane is kept for the next step at a jump and measured again when that step fails, at last from a point closer to
% the jump, which may be curved.
better = false;
d = st.H*st.g;
if ~(st.g'*d > 0)
    d = st.g;
end
if ~any(d)
    return
end
d = d/max(abs(d));
for back = [0.1 0.02]                      % from a point zb a little inside
    zb = st.z - back*d;
    [in, st] = inside(A, st, zb);
    if ~in
        continue
    end
    [t0, st] = distance(A, st, zb, d, back, 0.01*back);
    if ~isfinite(t0)
        continue
    end
    if ~isempty(st.normal) && st.normal'*d > 0
        [better, z, v, s, st] = step_in_plane(A, st, zb, st.normal/(t0*(st.normal'*d)), tol, 3);
    end
    if ~better
        [w, st] = tangent_plane(A, st, zb, d, t0, back);
        if any(w)
            st.normal = w/norm(w);
            [better, z, v, s, st] = step_in_plane(A, st, zb, w, tol, 6);
        end
    end
    if better
        break
    end
end
if better
    dz = z - st.z;
    g0 = st.g;
    st.z = z;
    st.v = v;
    st.s = s;
    st = derivatives(A, st);
    st.H = bfgs(st.H, dz, g0 - st.g);
end
end


function [w, st] = tangent_plane(A, st, zb, d, t0, h0)
% The plane w'(z - zb) = 1 that touches the jump: the distance t0 to the jump along d, seen from zb, changes by
% -w'e*t0 when the point moves by e.
w = zeros(A.n, 1);
for i = 1:A.n
    for h = [h0 -h0]
        e = zeros(A.n, 1);
        e(i) = h;
        [in, st] = inside(A, st, zb + e);
        if in
            [t, st] = distance(A, st, zb + e, d, h0, 0.01*h0);
            if isfinite(t)
                w(i) = -(t - t0)/(h*t0);
                break
            end
        end
    end
end
end


function [better, z, v, s, st] = step_in_plane(A, st, zb, w, tol, tries)
better = false;
z = st.z;
v = st.v;
s = st.s;
Hg = st.H*st.g;
Hw = st.H*w;
if ~(w'*Hw > 0)
    return
end
for depth = [0.9 0.99]                     % where the step ends, as a share of the distance from zb to the jump
    p = Hg - max((w'*Hg - depth)/(w'*Hw), 0)*Hw;
    p = p*min(1, 2/max(abs(p)));
    for k = 1:tries
        [vk, sk, st] = value(A, st, zb + p);
        if vk > st.v + tol
            better = true;
            z = zb + p;
            v = vk;
            s = sk;
            return
        end
        p = p/2;
    end
end
end


function [in, st] = inside(A, st, z)
[v, s, st] = value(A, st, z);
in = isfinite(v) && strcmp(s, st.s);
end


function [t, st] = distance(A, st, z, d, guess, tol)
% distance from z, which is inside, to the jump along d, up to tol; Inf if it is more than eight times the guess
lo = 0;
hi = guess;
while true
    [in, st] = inside(A, st, z + hi*d);
    if ~in
        break
    end
    lo = hi;
    hi = 2*hi;
    if hi > 8*guess
        t = Inf;
        return
    end
end
while hi - lo > tol
    m = (lo + hi)/2;
    [in, st] = inside(A, st, z + m*d);
    if in
        lo = m;
    else
        hi = m;
    end
end
t = (lo + hi)/2;
end


function [better, st] = neighbors(A, st, tol)
% points on both sides of every coordinate, at 0.1, 0.5 and 1.5 approximate standard deviations
c = -st.d2;
c(~(c > 1)) = 1;
sd = 1./sqrt(c);
best = -Inf;
st.n_neighbors = 0;
for i = 1:A.n
    for q = [-1.5 -0.5 -0.1 0.1 0.5 1.5]
        e = zeros(A.n, 1);
        e(i) = q*sd(i);
        [v, s, st] = value(A, st, st.z + e);
        st.n_neighbors = st.n_neighbors + 1;
        if v > best
            best = v;
            zb = st.z + e;
            sb = s;
        end
    end
end
st.check = best - st.v;
better = st.check > tol;
if better
    st.z = zb;
    st.v = best;
    st.s = sb;
end
end
