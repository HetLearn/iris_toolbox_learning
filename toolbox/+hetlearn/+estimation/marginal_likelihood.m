function varargout = marginal_likelihood(cmd, varargin)
%MARGINAL_LIKELIHOOD  Log marginal likelihood of a model from its posterior mode or from posterior draws.
%
%   v      = hetlearn.estimation.marginal_likelihood('laplace', lp, H)
%   [v, w] = hetlearn.estimation.marginal_likelihood('harmonic_mean', X, lp, lower, upper)
%   [v, w] = hetlearn.estimation.marginal_likelihood('harmonic_mean', X, lp, lower, upper, share)
%
%   'laplace'  lp  log posterior density at the mode (log likelihood plus log
%              prior); H  minus its second derivatives there
%              (hetlearn.estimation.hessian): v = lp + (n/2) log(2 pi)
%              - (1/2) log det H. NaN when H is not positive definite or has
%              missing rows (a mode at a bound).
%   'harmonic_mean'  Geweke's (1999) modified harmonic mean.
%              X   draws (rows), lp  log posterior density of each; lower, upper
%              columns with the bounds
%              share  shares of the draws inside the ellipsoids (default 0.1, 0.2,
%              ..., 0.9)
%              v   log marginal likelihood by share: minus the log of the mean of
%              g(u)/p(u), with p the posterior density times the likelihood of the
%              data and g the normal density with the mean and covariance of the
%              draws, cut off outside the ellipsoid that holds the share
%              w   largest weight of a single draw in each mean; values close to 1
%              mean that one draw decides the result
%              The mean is taken in the unbounded coordinates of
%              hetlearn.estimation.bounds, where the ellipsoids cannot cross a
%              bound.
%
%   Values from the two methods, and from the shares, should agree to a few tenths;
%   if they do not, the posterior is far from normal or the chains are too short.
%
%   See also hetlearn.compare_estimates.

switch cmd
    case 'laplace'
        varargout{1} = laplace(varargin{:});
    case 'harmonic_mean'
        [varargout{1:2}] = harmonic_mean(varargin{:});
    otherwise
        error('hetlearn:estimation:marginal', 'Unknown call hetlearn.estimation.marginal_likelihood(''%s'', ...).', ...
            char(cmd));
end
end


function v = laplace(lp, H)
v = NaN;
n = size(H, 1);
if any(~isfinite(H(:)))
    return
end
[R, p] = chol((H + H')/2);
if p == 0
    v = lp + n/2*log(2*pi) - sum(log(diag(R)));
end
end


function [v, w] = harmonic_mean(X, lp, lower, upper, share)
if nargin < 5 || isempty(share)
    share = 0.1:0.1:0.9;
end
[N, n] = size(X);
v = NaN(size(share));
w = NaN(size(share));
U = zeros(N, n);
lj = zeros(N, 1);                          % log |dx/du| of every draw
for i = 1:n
    b = ones(N, 1);
    U(:, i) = hetlearn.estimation.bounds('free', X(:, i), lower(i)*b, upper(i)*b);
    lj = lj + log(hetlearn.estimation.bounds('slope', U(:, i), lower(i)*b, upper(i)*b));
end
[R, p] = chol(cov(U));
if p ~= 0 || any(~isfinite(U(:)))
    return
end
q = sum(((U - mean(U, 1))/R).^2, 2);       % distance from the mean
lg = -n/2*log(2*pi) - sum(log(diag(R))) - q/2;
r = lg - (lp(:) + lj);
for k = 1:numel(share)
    in = q <= 2*gammaincinv(share(k), n/2);     % quantile of the chi-square distribution with n degrees of freedom
    if ~any(in)
        continue
    end
    a = r(in) - log(share(k));
    top = max(a);
    s = sum(exp(a - top));
    v(k) = -(top + log(s) - log(N));
    w(k) = 1/s;
end
end
