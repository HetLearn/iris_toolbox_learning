function [lp, ll, lprior, out] = posterior(E, x)
%POSTERIOR  Log posterior density of the parameters, up to the marginal likelihood.
%
%   [lp, ll, lprior, out] = hetlearn.estimation.posterior(E, x)
%
%   Inputs
%     E       hetlearn.estimation.problem
%     x       column of parameter values in the order of E.names
%
%   Outputs
%     lp      ll + lprior; -Inf outside the bounds and without a likelihood
%     ll      log likelihood (hetlearn.estimation.likelihood); -Inf outside the
%             bounds, where it is not computed
%     lprior  log prior density: independent priors, each divided by its mass
%             between the bounds, so that it integrates to one there
%     out     second output of hetlearn.estimation.likelihood
%
%   See also hetlearn.estimation.prior, hetlearn.estimation.likelihood.

x = x(:);
lprior = 0;
for i = 1:numel(E.par)
    p = E.par(i);
    if ~(x(i) >= p.lower && x(i) <= p.upper)
        lprior = -Inf;
        break
    end
    lprior = lprior + hetlearn.estimation.prior('logpdf', p.prior, x(i)) - p.log_mass;
end
if ~isfinite(lprior)
    lp = -Inf;
    ll = -Inf;
    lprior = -Inf;
    out = struct('reason', 'outside the bounds', 'error', [], 'signature', '', 'llt', [], 'err', [], 'events', []);
    return
end
[ll, out] = hetlearn.estimation.likelihood(E, x);
lp = ll + lprior;
end
