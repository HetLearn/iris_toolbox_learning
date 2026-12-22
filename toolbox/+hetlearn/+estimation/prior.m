function varargout = prior(cmd, varargin)
%PRIOR  Prior distributions: density, distribution function, quantiles and moments.
%
%   p        = hetlearn.estimation.prior('new', shape, p1, p2)
%   lp       = hetlearn.estimation.prior('logpdf', p, x)
%   u        = hetlearn.estimation.prior('cdf', p, x)
%   x        = hetlearn.estimation.prior('quantile', p, u)
%   m        = hetlearn.estimation.prior('mean', p, lower, upper)
%   s        = hetlearn.estimation.prior('text', p)
%
%   shape             p1, p2                     density on its support
%   'normal'          mean, standard deviation   normal
%   'gamma'           mean, standard deviation   x^(k-1) exp(-x/theta), x > 0
%   'beta'            mean, standard deviation   x^(a-1) (1-x)^(b-1), 0 < x < 1
%   'inv_gamma'       mean, standard deviation   x^(-nu-1) exp(-s/(2 x^2)), x > 0: the prior of a standard
%                     (which may be Inf)         deviation, 'inv_gamma_pdf' of Dynare (type 1)
%   'inv_gamma_scale' scale s0, degrees of       the same density with s = nu s0^2, as An and Schorfheide
%                     freedom nu                 (2007) write it
%   'uniform'         lower end, upper end       constant
%
%   p   struct: .shape, .p1, .p2 (as given), .a, .b (parameters of the density: normal mean and standard
%       deviation, gamma k and theta, beta a and b, inverse gamma s and nu, uniform ends), .lower, .upper
%       (support), .mean, .sd (moments of the prior; sd Inf or NaN when it does not exist)
%   lp  log density, -Inf outside the support; x, u may be arrays
%   m   mean of the prior cut off at lower and upper
%
%   See also hetlearn.estimation.problem, hetlearn.estimation.posterior.

switch cmd
    case 'new'
        varargout{1} = new_prior(varargin{:});
    case 'logpdf'
        varargout{1} = logpdf(varargin{:});
    case 'cdf'
        varargout{1} = cdf(varargin{:});
    case 'quantile'
        varargout{1} = quantile_of(varargin{:});
    case 'mean'
        varargout{1} = mean_between(varargin{:});
    case 'text'
        varargout{1} = as_text(varargin{:});
    otherwise
        error('hetlearn:estimation:prior', 'Unknown call hetlearn.estimation.prior(''%s'', ...).', char(cmd));
end
end


% =========================================================================
function p = new_prior(shape, p1, p2)
ID = 'hetlearn:estimation:prior';
SHAPES = {'normal', 'gamma', 'beta', 'inv_gamma', 'inv_gamma_scale', 'uniform'};
if ~((ischar(shape) || isstring(shape)) && any(strcmp(char(shape), SHAPES)))
    error(ID, 'A prior must be one of: %s.', strjoin(SHAPES, ', '));
end
shape = char(shape);
isnum = @(v) isnumeric(v) && isscalar(v) && isreal(v) && ~isnan(v);
if ~isnum(p1) || ~isnum(p2) || ~isfinite(p1)
    error(ID, 'Prior ''%s'': p1 and p2 must be numbers.', shape);
end
p = struct('shape', shape, 'p1', double(p1), 'p2', double(p2), 'a', NaN, 'b', NaN, 'lower', 0, 'upper', Inf, ...
    'mean', double(p1), 'sd', double(p2));
p1 = p.p1;
p2 = p.p2;
if ~strcmp(shape, 'uniform') && ~(p2 > 0)
    error(ID, 'Prior ''%s'': p2 must be positive (it is %g).', shape, p2);
end
if ~isfinite(p2) && ~strcmp(shape, 'inv_gamma')
    error(ID, 'Prior ''%s'': p2 must be finite.', shape);
end
if any(strcmp(shape, {'gamma', 'inv_gamma', 'inv_gamma_scale'})) && ~(p1 > 0)
    error(ID, 'Prior ''%s'': p1 must be positive (it is %g).', shape, p1);
end
switch shape
    case 'normal'
        p.a = p1;
        p.b = p2;
        p.lower = -Inf;
    case 'gamma'
        p.a = (p1/p2)^2;
        p.b = p2^2/p1;
    case 'beta'
        if ~(p1 > 0 && p1 < 1 && p2^2 < p1*(1 - p1))
            error(ID, ['Prior ''beta'': the mean must be in (0, 1) and the variance below mean*(1 - mean) ' ...
                '(mean %g, standard deviation %g).'], p1, p2);
        end
        n = p1*(1 - p1)/p2^2 - 1;
        p.a = p1*n;
        p.b = (1 - p1)*n;
        p.upper = 1;
    case 'inv_gamma'
        [p.a, p.b] = from_moments(p1, p2);
    case 'inv_gamma_scale'
        p.a = p2*p1^2;
        p.b = p2;
        [p.mean, p.sd] = ig_moments(p.a, p.b);
    case 'uniform'
        if ~(p1 < p2)
            error(ID, 'Prior ''uniform'': p1 must be below p2 (they are %g and %g).', p1, p2);
        end
        p.a = p1;
        p.b = p2;
        p.lower = p1;
        p.upper = p2;
        p.mean = (p1 + p2)/2;
        p.sd = (p2 - p1)/sqrt(12);
end
end


function [s, nu] = from_moments(mu, sd)
% s and nu of the inverse gamma with this mean and standard deviation. The second moment is s/(nu - 2), so
% s = (nu - 2)(mu^2 + sd^2), and mu/sqrt(mu^2 + sd^2) = sqrt((nu - 2)/2) Gamma((nu-1)/2)/Gamma(nu/2) rises
% from 0 (nu = 2) to 1: bisection in log(nu - 2). An infinite sd is the case nu = 2.
if isinf(sd)
    nu = 2;
    s = 2*mu^2/pi;                        % mean sqrt(s/2) Gamma(1/2)/Gamma(1)
    return
end
want = log(mu) - 0.5*log(mu^2 + sd^2);
f = @(z) 0.5*(z - log(2)) + gammaln((exp(z) + 1)/2) - gammaln((exp(z) + 2)/2) - want;
lo = -60;
hi = 60;
for k = 1:200
    mid = (lo + hi)/2;
    if f(mid) > 0
        hi = mid;
    else
        lo = mid;
    end
end
d = exp((lo + hi)/2);
nu = 2 + d;
s = d*(mu^2 + sd^2);
end


function [mu, sd] = ig_moments(s, nu)
mu = NaN;
sd = NaN;
if nu > 1
    mu = sqrt(s/2)*exp(gammaln((nu - 1)/2) - gammaln(nu/2));
    sd = Inf;
end
if nu > 2
    sd = sqrt(s/(nu - 2) - mu^2);
end
end


function lp = logpdf(p, x)
a = p.a;
b = p.b;
lp = -Inf(size(x));
in = x > p.lower & x < p.upper;
if strcmp(p.shape, 'uniform')
    in = x >= p.lower & x <= p.upper;
end
y = x(in);
switch p.shape
    case 'normal'
        v = -0.5*log(2*pi) - log(b) - 0.5*((y - a)/b).^2;
    case 'gamma'
        v = -gammaln(a) - a*log(b) + (a - 1)*log(y) - y/b;
    case 'beta'
        v = -betaln(a, b) + (a - 1)*log(y) + (b - 1)*log1p(-y);
    case {'inv_gamma', 'inv_gamma_scale'}
        v = log(2) - gammaln(b/2) + (b/2)*log(a/2) - (b + 1)*log(y) - a./(2*y.^2);
    case 'uniform'
        v = -log(b - a)*ones(size(y));
end
lp(in) = v;
end


function u = cdf(p, x)
a = p.a;
b = p.b;
y = min(max(x, p.lower), p.upper);
switch p.shape
    case 'normal'
        u = 0.5*erfc(-(y - a)/(b*sqrt(2)));
    case 'gamma'
        u = gammainc(y/b, a);
    case 'beta'
        u = betainc(y, a, b);
    case {'inv_gamma', 'inv_gamma_scale'}
        u = gammainc(a./(2*y.^2), b/2, 'upper');     % 1/x^2 has a gamma distribution
        u(y == 0) = 0;
    case 'uniform'
        u = (y - a)/(b - a);
end
end


function x = quantile_of(p, u)
a = p.a;
b = p.b;
switch p.shape
    case 'normal'
        x = a - b*sqrt(2)*erfcinv(2*u);
    case 'gamma'
        x = b*gammaincinv(u, a);
    case 'beta'
        x = betaincinv(u, a, b);
    case {'inv_gamma', 'inv_gamma_scale'}
        x = sqrt(a./(2*gammaincinv(u, b/2, 'upper')));
    case 'uniform'
        x = a + (b - a)*u;
end
end


function m = mean_between(p, lower, upper)
% x times the density is again a density of the same family, with another first parameter, times the mean:
% the mean between the bounds is p.mean times a ratio of two probabilities
a = p.a;
b = p.b;
v = min(max([lower, upper], p.lower), p.upper);
u = diff(cdf(p, v));
switch p.shape
    case 'normal'
        m = a - b^2*diff(exp(-0.5*((v - a)/b).^2)/(b*sqrt(2*pi)))/u;
    case 'gamma'
        m = p.mean*diff(gammainc(v/b, a + 1))/u;
    case 'beta'
        m = p.mean*diff(betainc(v, a + 1, b))/u;
    case {'inv_gamma', 'inv_gamma_scale'}
        q = gammainc(a./(2*v.^2), (b - 1)/2, 'upper');
        q(v == 0) = 0;
        m = p.mean*diff(q)/u;
    case 'uniform'
        m = mean(v);
end
end


function s = as_text(p)
switch p.shape
    case 'uniform'
        s = sprintf('uniform on [%g, %g]', p.p1, p.p2);
    case 'inv_gamma_scale'
        s = sprintf('inverse gamma, scale %g, %g degrees of freedom', p.p1, p.p2);
    otherwise
        s = sprintf('%s, mean %g, sd %g', strrep(p.shape, 'inv_gamma', 'inverse gamma'), p.p1, p.p2);
end
end
