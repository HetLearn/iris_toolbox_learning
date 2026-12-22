function R = hessian(f, x, lower, upper, scale, varargin)
%HESSIAN  Second derivatives of a log density at its maximum, and the covariance they imply.
%
%   R = hetlearn.estimation.hessian(f, x, lower, upper, scale)
%   R = hetlearn.estimation.hessian(..., 'print', false)
%
%   Inputs
%     f       [v, sig] = f(x) as in hetlearn.estimation.maximize
%     x       column, the maximum
%     lower, upper  columns, bounds
%     scale   column, the size of a large change of each parameter
%
%   Output R
%     .x, .value  the maximum and f(x)
%     .matrix     minus the second derivatives (n x n; NaN in the rows of a
%                 parameter at a bound)
%     .at_bound   true for a parameter whose maximum is at a bound: the density
%                 still rises there, so it has a slope and no curvature
%     .slope      for those, the derivative of f toward the bound; NaN otherwise
%     .at_jump    true for a parameter along which f jumps, or has no value, within a
%                 tenth of a conditional standard deviation from x, alone or together
%                 with another parameter
%     .center     where the derivatives are taken: x, or a point beside it when f
%                 jumps along a single parameter
%     .covariance, .sd   inverse of .matrix over the other parameters, and the
%                 square roots of its diagonal (NaN when not positive definite)
%     .positive_definite
%     .smallest_eigenvalue, .direction   smallest eigenvalue of the matrix scaled
%                 to ones on its diagonal, and its eigenvector, in units of the
%                 conditional standard deviations and with largest element 1: the
%                 combination of parameters about which the data and the prior say
%                 least (or, when the eigenvalue is not positive, along which x is
%                 no maximum)
%     .step       steps used
%     .jumps      cell of texts: parameters or pairs whose points have another
%                 signature than x, so that their derivatives may contain a jump
%     .n_eval
%
%   The step of each parameter is a tenth of its conditional standard deviation,
%   found from the curvature itself, and smaller where that is needed to stay
%   between the bounds or on one side of a jump. The mixed derivatives come from
%   two points per pair, f(x + h_i + h_j) and f(x - h_i - h_j), with the values
%   along each axis; at a jump from the two opposite corners, and if these jump
%   too, from four points at a quarter of the step.
%
%   A maximum can lie at the edge of a jump: the density falls smoothly on one side
%   and drops on the other. Differences across the edge measure the drop and not the
%   curvature. The derivatives are then taken a small step away from the edge: every
%   parameter along which f jumps moves a quarter of its step to the side without a
%   jump, and the steps around that point are a quarter as large. The matrix
%   describes the smooth side only: good for the first proposals of a sampler, but
%   not for a Laplace approximation, which needs a normal density on every side.
%
%   The matrix is returned as it is: a matrix that is not positive definite is
%   reported, not repaired.
%
%   See also hetlearn.estimation.maximize, hetlearn.estimation.marginal_likelihood.

ip = inputParser;
ip.addParameter('print', false);
ip.parse(varargin{:});
x = x(:);
n = numel(x);
[v0, s0] = f(x);
ne = 1;
R = struct('x', x, 'value', v0, 'matrix', NaN(n), 'at_bound', false(n, 1), 'slope', NaN(n, 1), 'at_jump', false(n, 1), 'center', x, ...
    'covariance', NaN(n), 'sd', NaN(n, 1), 'positive_definite', false, 'smallest_eigenvalue', NaN, ...
    'direction', NaN(n, 1), 'step', NaN(n, 1), 'jumps', {{}}, 'n_eval', 0);
if ~isfinite(v0)
    error('hetlearn:estimation:hessian', 'The function has no value at x.');
end
F = struct('f', f, 's0', s0, 'lower', lower(:), 'upper', upper(:), 'scale', scale(:));
for i = 1:n
    if min(x(i) - lower(i), upper(i) - x(i)) < 1e-3*scale(i)
        [g, k] = slope_to_bound(F, x, v0, i);
        ne = ne + k;
        if g > 0
            R.at_bound(i) = true;
            R.slope(i) = g;
        end
    end
end
fr = find(~R.at_bound)';

% ---- steps and second derivatives of one parameter -------------------------------------------------------
h = 0.1*scale(:);
vp = NaN(n, 1);
vm = NaN(n, 1);
c = NaN(n, 1);
side = zeros(n, 1);
clean = true(n, 1);
for i = fr
    [h(i), vp(i), vm(i), c(i), side(i), clean(i), k, R.at_jump(i)] = along(F, x, v0, i, h(i), 0.1, true);
    ne = ne + k;
end
if any(side ~= 0)                          % the maximum is at a jump: go on from a point beside it
    h0 = h;
    for r = 1:6
        z = x + side.*h/4;
        [vz, s] = f(z);
        ne = ne + 1;
        if isfinite(vz) && strcmp(s, s0)
            R.center = z;
            break
        end
        h = h/2;
    end
    if isequal(R.center, x)
        h = h0;
        clean(side ~= 0) = false;
    else
        v0 = vz;
        h(~clean) = 0.1*scale(~clean);
        for i = fr
            [h(i), vp(i), vm(i), c(i), ~, clean(i), k] = along(F, R.center, v0, i, h(i)/4, 0.025, false);
            ne = ne + k;
        end
    end
end
for i = fr
    R.matrix(i, i) = c(i);
    if ~clean(i)
        R.jumps{end+1} = sprintf('%d', i);
    end
    if ip.Results.print
        fprintf('    curvature of parameter %d of %d: conditional sd %.3g, step %.2g\n', i, n, 1/sqrt(max(c(i), 0)), h(i));
    end
end

% ---- mixed derivatives --------------------------------------------------------------------------------------
x = R.center;
for a = 1:numel(fr)
    for b = a+1:numel(fr)
        i = fr(a);
        j = fr(b);
        ei = zeros(n, 1);
        ej = zeros(n, 1);
        ei(i) = h(i);
        ej(j) = h(j);
        rim = vp(i) + vm(i) + vp(j) + vm(j) - 2*v0;
        [v1, s1] = f(x + ei + ej);
        [v2, s2] = f(x - ei - ej);
        ne = ne + 2;
        if isfinite(v1 + v2) && strcmp(s1, s0) && strcmp(s2, s0)
            d = (v1 + v2 - rim)/(2*h(i)*h(j));
        else
            R.at_jump([i j]) = true;
            [v1, s1] = f(x + ei - ej);
            [v2, s2] = f(x - ei + ej);
            ne = ne + 2;
            if isfinite(v1 + v2) && strcmp(s1, s0) && strcmp(s2, s0)
                d = -(v1 + v2 - rim)/(2*h(i)*h(j));
            else
                v = zeros(2);
                ok = true;
                sg = [1 -1];
                for p = 1:2
                    for q = 1:2
                        [v(p, q), s] = f(x + (sg(p)*ei + sg(q)*ej)/4);
                        ne = ne + 1;
                        ok = ok && isfinite(v(p, q)) && strcmp(s, s0);
                    end
                end
                d = (v(1, 1) - v(1, 2) - v(2, 1) + v(2, 2))/(4*h(i)*h(j)/16);
                if ~ok
                    R.jumps{end+1} = sprintf('%d, %d', i, j);
                end
            end
        end
        R.matrix(i, j) = -d;
        R.matrix(j, i) = -d;
    end
    if ip.Results.print
        fprintf('    mixed derivatives: %d of %d parameters, %d evaluations\n', a, numel(fr), ne);
    end
end
R.step = h;
R.step(R.at_bound) = NaN;
R.n_eval = ne;
if isempty(fr)
    R.positive_definite = true;
    return
end
M = R.matrix(fr, fr);
dg = diag(M);
if any(~isfinite(M(:)))
    return
end
D = diag(1./sqrt(max(abs(dg), realmin)));
C = D*M*D;
C = (C + C')/2;
[V, L] = eig(C, 'vector');
[R.smallest_eigenvalue, k] = min(L);
R.direction = zeros(n, 1);
R.direction(fr) = V(:, k)/max(abs(V(:, k)));
[~, p] = chol(C);
R.positive_definite = p == 0 && R.smallest_eigenvalue > 1e-10;
if R.positive_definite
    S = D*(C \ eye(numel(fr)))*D;
    R.covariance(fr, fr) = (S + S')/2;
    R.sd(fr) = sqrt(diag(S));
end
end


function [g, ne] = slope_to_bound(F, x, v0, i)
% derivative toward the bound next to x(i), from a point on the other side
d = 1e-3*F.scale(i);
if F.upper(i) - x(i) < x(i) - F.lower(i)
    d = -d;
end
for ne = 1:10
    [v, ok] = value(F, x, i, d);
    if ok
        break
    end
    d = d/2;
end
g = (v0 - v)/abs(d);
end


function [h, vp, vm, c, side, clean, ne, jump] = along(F, z, v0, i, h, share, beside)
% Values at z(i) + h and z(i) - h and the second derivative c, with h the given share of the conditional standard
% deviation. beside: if there is a jump on one side only, c comes from the points at h and 2h on the other side, side
% says which (1 or -1), and vp and vm are of no use. clean: no jump between the points of c. jump: there is one within
% the given share of the standard deviation.
room = min(z(i) - F.lower(i), F.upper(i) - z(i));
h = min(h, 0.9*room);
ne = 0;
small = false;                             % true after a jump: no larger step any more
for r = 1:12
    [vp, okp] = value(F, z, i, h);
    [vm, okm] = value(F, z, i, -h);
    ne = ne + 2;
    side = beside*(okp - okm);
    if side == 0
        c = -(vp - 2*v0 + vm)/h^2;
        clean = okp && okm;
    else
        [v2, clean] = value(F, z, i, 2*side*h);
        ne = ne + 1;
        v1 = vp;
        if side < 0
            v1 = vm;
        end
        c = -(v2 - 2*v1 + v0)/h^2;
    end
    if clean && c > 0
        t = share/sqrt(c);
        done = h <= 1.5*t && (h >= 0.5*t || small || h >= 0.89*room);
        if h < 0.5*t && ~small
            next = min(t, 0.9*room);
        else
            next = min(t, h/2);
        end
    elseif clean                           % no curvature: a larger step, up to the scale
        done = small || h >= 0.5*min(F.scale(i), 0.9*room);
        next = min(4*h, 0.9*room);
    else                                   % a jump or no value: a smaller step
        done = r >= 10;
        small = true;
        next = h/2;
    end
    if done || r == 12
        break
    end
    h = next;
end
jump = side ~= 0 || ~clean;
if nargout > 7 && ~jump && small && c > 0  % the steps became smaller because of a jump: is it that close?
    [~, okp] = value(F, z, i, share/sqrt(c));
    [~, okm] = value(F, z, i, -share/sqrt(c));
    ne = ne + 2;
    jump = ~(okp && okm);
end
end


function [v, ok] = value(F, z, i, d)
% f at z with z(i) moved by d; ok: inside the bounds, with a value and on the side of the maximum
z(i) = z(i) + d;
v = NaN;
ok = false;
if z(i) >= F.lower(i) && z(i) <= F.upper(i)
    [v, s] = F.f(z);
    ok = isfinite(v) && strcmp(s, F.s0);
end
end
