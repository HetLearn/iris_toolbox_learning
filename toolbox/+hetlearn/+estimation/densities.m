function T = densities(par, x, sd, X)
%DENSITIES  Prior and posterior densities on a grid, for figures.
%
%   T = hetlearn.estimation.densities(par, x, sd, X)
%
%   Inputs
%     par   parameters (hetlearn.estimation.problem)
%     x     posterior mode; sd  standard deviations from the Hessian there (NaN =
%           not available)
%     X     posterior draws (rows), or [] for the normal approximation at the mode
%
%   Output
%     T     table with 200 rows per parameter: name, x, prior (inside the bounds),
%           posterior: a kernel estimate from the draws (Gaussian kernel, Silverman's
%           bandwidth, reflected at the bounds), or the normal density with mean x
%           and standard deviation sd cut off at the bounds; NaN without either
%
%   See also hetlearn.plot_estimates.

K = 200;
n = numel(par);
name = cell(K*n, 1);
V = NaN(K*n, 3);
for i = 1:n
    p = par(i);
    u = hetlearn.estimation.prior('cdf', p.prior, [p.lower, p.upper]);
    r = hetlearn.estimation.prior('quantile', p.prior, u(1) + (u(2) - u(1))*[0.005 0.995]);
    if ~isempty(X)
        s = sort(X(:, i));
        w = s([max(1, round(0.001*end)), round(0.999*end)])';
    elseif isfinite(sd(i))
        w = x(i) + [-4 4]*sd(i);
    else
        w = [x(i) x(i)];
    end
    lo = max(p.lower, min(r(1), w(1)));
    hi = min(p.upper, max(r(2), w(2)));
    g = linspace(lo, hi, K)';
    y = exp(hetlearn.estimation.prior('logpdf', p.prior, g) - p.log_mass);
    y(~isfinite(y)) = NaN;                 % a density that is infinite at a bound
    z = NaN(K, 1);
    if ~isempty(X)
        z = kernel(g, X(:, i), p.lower, p.upper);
    elseif isfinite(sd(i))
        phi = @(q) 0.5*erfc(-(q - x(i))/(sd(i)*sqrt(2)));
        z = exp(-0.5*((g - x(i))/sd(i)).^2)/(sd(i)*sqrt(2*pi))/(phi(p.upper) - phi(p.lower));
    end
    k = (i-1)*K + (1:K);
    name(k) = {p.name};
    V(k, :) = [g, y, z];
end
T = table(name, V(:, 1), V(:, 2), V(:, 3), 'VariableNames', {'name', 'x', 'prior', 'posterior'});
end


function z = kernel(g, x, lower, upper)
N = numel(x);
s = sort(x);
iq = (s(round(0.75*N)) - s(max(1, round(0.25*N))))/1.349;
b = 0.9*min(std(x), iq)*N^(-1/5);
if ~(b > 0)
    z = NaN(size(g));
    return
end
y = x;
if isfinite(lower)
    y = [y; 2*lower - x];
end
if isfinite(upper)
    y = [y; 2*upper - x];
end
z = zeros(size(g));
for k = 1:numel(g)
    z(k) = sum(exp(-0.5*((g(k) - y)/b).^2));
end
z = z/(N*b*sqrt(2*pi));
end
