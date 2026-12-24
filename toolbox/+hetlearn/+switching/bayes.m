function varargout = bayes(cmd, varargin)
%BAYES  Shares of forecasting rules as model probabilities (switching.rule = 'bayes'; docs/USER_GUIDE.md section 7.2).
%
%   V         = hetlearn.switching.bayes('start', Sigma, N, prior_obs)
%   [lp, V]   = hetlearn.switching.bayes('density', V, E, forgetting)
%   [n, logw] = hetlearn.switching.bayes('weights', logw, lp, forgetting)
%
%   Agents treat the N forecasting rules of a share group as statistical models of the group's p variables
%   and weight each by its posterior probability (Bayesian model averaging, as in Evans, Honkapohja,
%   Sargent and Williams 2013, 'Bayesian model averaging, learning, and model selection'). With the
%   forecast errors e_{k,t} of rule k and the forgetting factor l:
%       w_{k,t|t}   ~  w_{k,t|t-1} p_k(x_t)
%       w_{k,t+1|t} ~  w_{k,t|t}^l
%   l = 1 is Bayes' rule; with l < 1 an error that is j quarters old counts l^j (dynamic model averaging,
%   Raftery, Karny and Ettler 2010, Technometrics 52(1)). The weights w_{t+1|t} are the shares of the rules in the
%   aggregate forecast made in the next quarter.
%   p_k is the density that rule k gives to the data: normal errors with mean zero and an unknown covariance
%   matrix, learned from the rule's own past errors. With an inverse Wishart prior this is a multivariate
%   Student t density with m_t degrees of freedom and scale matrix S_{k,t}/m_t,
%       S_{k,t+1} = l (S_{k,t} + e_{k,t} e_{k,t}'),   m_{t+1} = l (m_t + 1).
%
%   'start'    Sigma      p x p covariance matrix of the errors before any data (the engine takes the one
%                         of RE forecasts)
%              N          number of rules;  prior_obs  quarters of data that Sigma counts for, > 0
%              V          struct .S (p x p x N) = prior_obs*Sigma for every rule, .m = prior_obs
%   'density'  E          p x N forecast errors of the quarter
%              lp         1 x N log densities; NaN, and V unchanged, when an error is missing
%   'weights'  logw       G x N log weights in force (rows: share groups or simulated economies);
%                         -Inf = a rule with share 0, which it keeps
%              lp         G x N log densities of the quarter's data
%              n, logw    shares of the next quarter and their logs; NaN where a density is NaN
%
%   With one rule better than the others l = 1 drives its share to 1 for good; the past decides
%   less with l < 1.
%
%   See also hetlearn.switching.discrete_choice_n, hetlearn.engine.update_learning.

switch cmd
    case 'start'
        [Sigma, N, m] = varargin{:};
        [~, bad] = chol((Sigma + Sigma')/2);
        if bad || any(~isfinite(Sigma(:))) || rcond(Sigma) < 1e-12
            error('hetlearn:switching:bayesStart', ['switching.rule = ''bayes'': the covariance matrix of the forecast ' ...
                'errors of a share group of %d variable(s) is singular (fewer shocks than variables?). ' ...
                'shares.structure = ''per_variable'' gives every variable its own shares.'], size(Sigma, 1));
        end
        varargout{1} = struct('S', repmat(m*(Sigma + Sigma')/2, 1, 1, N), 'm', m);
    case 'density'
        [varargout{1:2}] = density(varargin{:});
    case 'weights'
        [varargout{1:2}] = weights(varargin{:});
    otherwise
        error('hetlearn:switching:call', 'Unknown call hetlearn.switching.bayes(''%s'', ...).', cmd);
end
end


% =========================================================================
function [lp, V] = density(V, E, l)
[p, N] = size(E);
lp = NaN(1, N);
if any(~isfinite(E(:)))
    return
end
c = gammaln((V.m + p)/2) - gammaln(V.m/2) - p/2*log(pi);
for k = 1:N
    [C, bad] = chol(V.S(:, :, k), 'lower');
    if bad
        error('hetlearn:switching:bayesErrors', ['switching.rule = ''bayes'': the past forecast errors of rule %d of a share ' ...
            'group of %d variables are collinear, so they have no density. shares.structure = ''per_variable'' gives every ' ...
            'variable its own shares.'], k, p);
    end
    u = C \ E(:, k);
    lp(k) = c - sum(log(diag(C))) - (V.m + p)/2*log1p(u'*u);
    V.S(:, :, k) = l*(V.S(:, :, k) + E(:, k)*E(:, k)');
end
V.m = l*(V.m + 1);
end


function [n, logw] = weights(logw, lp, l)
logw = l*(logw + lp);
top = max(logw, [], 2);
bad = any(isnan(logw), 2) | top == -Inf;
logw = logw - top;
logw = logw - log(sum(exp(logw), 2));
logw(bad, :) = NaN;
n = exp(logw);
end
