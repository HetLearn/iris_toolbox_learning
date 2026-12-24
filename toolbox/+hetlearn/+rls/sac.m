function varargout = sac(varargin)
%SAC  Sample autocorrelation learning: beliefs of an AR(1) PLM from the sample mean and the autocorrelation.
%
%   [phi, R] = hetlearn.rls.sac(phi, R, z, y, g)               % one step, arguments of hetlearn.rls.update
%   hetlearn.rls.sac('check', sys, who)                        % error unless every PLM is an AR(1) with a constant
%   [phi, R] = hetlearn.rls.sac('sample', x)                   % beliefs from a sample x_0, ..., x_T
%   [phi, R] = hetlearn.rls.sac('start', phi, R)               % beliefs given as alpha and beta
%
%   The agents know that x fluctuates around a mean and is correlated with its last value. They
%   compute the sample mean a, the sample variance v and the first-order sample autocorrelation b,
%   and forecast with x_t = a + b (x_{t-1} - a) (Hommes and Sorger 1998; Hommes and Zhu 2014, Journal
%   of Economic Theory 150). With the gain g of the quarter (gain.rule):
%       e_t = x_t - a_{t-1},   u_t = x_{t-1} - a_{t-1}
%       a_t = a_{t-1} + g e_t
%       v_t = v_{t-1} + g (e_t^2 - v_{t-1})
%       b_t = b_{t-1} + g (e_t u_t - b_{t-1} e_t^2)/v_t
%   This is the recursive form of the sample moments. With g = 1/(t+1) it differs from the
%   moments of the whole sample by terms of order 1/t; a constant g weights recent data more.
%
%   Difference from recursive least squares on the same PLM: the constant and the slope are not free, the
%   constant is a (1 - b). A learning equilibrium is the same under both (beliefs.init.method =
%   'equilibrium'). b is an autocorrelation: u_t = (1 - g_{t-1}) e_{t-1}, and once the initial beliefs have
%   lost their weight |b_t| <= sqrt(1 - g) with a constant gain and |b_t| < 1 with a decreasing one, so the
%   PLM is then stationary by itself. |b_t| can exceed one in the first quarters if the data start far from the
%   initial mean, and for some quarters with an endogenous gain that rises quickly: the general bound is the
%   largest (1 - g_{s-1}) sqrt(g_s/(g_{s-1} (1 - g_s))) over the quarters s.
%
%   The beliefs are stored as those of any other AR(1) PLM, phi = [a (1 - b); b] and
%   R = [1 a; a a^2 + v], the second moments of [1; x_{t-1}] that a and v imply. The forecast in the
%   model, the records and the projection facility therefore work as with hetlearn.rls.update.
%
%   Inputs of a step: phi, R as above; z = [1; x_{t-1}]; y = x_t; g the gain.
%
%   See also hetlearn.rls.update, hetlearn.rls.kf, hetlearn.engine.update_learning.

if ~ischar(varargin{1})
    [varargout{1:2}] = step(varargin{:});
    return
end
switch varargin{1}
    case 'check'
        check(varargin{2:end});
    case 'sample'
        [varargout{1:2}] = sample(varargin{2});
    case 'start'
        [varargout{1:2}] = start(varargin{2:3});
    otherwise
        error('hetlearn:rls:call', 'Unknown call hetlearn.rls.sac(''%s'', ...).', varargin{1});
end
end


% =========================================================================
function [phi, R] = step(phi, R, z, y, g)
b = phi(2);
a = R(1, 2);
v = R(2, 2) - a^2;
e = y - a;
u = z(2) - a;
a = a + g*e;
v = v + g*(e^2 - v);
if v > 0                              % v = 0 only without any variation in the data
    b = b + g*(e*u - b*e^2)/v;
end
[phi, R] = beliefs(a, b, v);
end


function [phi, R] = beliefs(a, b, v)
phi = [a*(1 - b); b];
R = [1, a; a, a^2 + v];
end


function [phi, R] = sample(x)
% sample mean, variance and first-order autocorrelation of x_0, ..., x_T (missing values left out)
x = x(:);
ok = isfinite(x);
a = mean(x(ok));
d = x - a;
v = mean(d(ok).^2);
pr = ok(2:end) & ok(1:end-1);
if nnz(pr) < 2 || ~(v > 0)
    error('hetlearn:init:shortSample', ['Sample autocorrelation learning: the training sample has %d pairs of ' ...
        'consecutive observations and variance %.3g.'], nnz(pr), v);
end
p = d(2:end).*d(1:end-1);
b = sum(p(pr))/sum(d(ok).^2);
[phi, R] = beliefs(a, b, v);
end


function [phi, R] = start(phi, R)
% alpha and beta given by the user: the mean is alpha/(1 - beta), the variance the one in R
if ~(abs(phi(2)) < 1)
    error('hetlearn:rls:sacStart', ['Sample autocorrelation learning: the initial slope is an autocorrelation ' ...
        'and must lie between -1 and 1; it is %.6g.'], phi(2));
end
v = R(2, 2)/R(1, 1) - (R(1, 2)/R(1, 1))^2;
[phi, R] = beliefs(phi(1)/(1 - phi(2)), phi(2), v);
end


function check(sys, who)
if isempty(sys)
    return
end
for i = 1:numel(sys.eq)
    e = sys.eq(i);
    if ~(logical(e.constant) && numel(e.reg_names) == 1 && strcmp(e.reg_names{1}, e.target) && isequal(e.reg_lags, 1))
        error('hetlearn:rls:sacPlm', ['beliefs.update = ''sac''%s learns the mean and the first-order autocorrelation ' ...
            'of a variable, so its PLM must be an AR(1) with a constant (beliefs.plm.default = ''ar1''); the PLM ' ...
            'of %s is not.'], who, e.target);
    end
end
end
