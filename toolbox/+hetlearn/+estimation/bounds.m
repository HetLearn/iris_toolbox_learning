function y = bounds(cmd, v, lower, upper)
%BOUNDS  Map between the bounded values of the parameters and unbounded coordinates.
%
%   u = hetlearn.estimation.bounds('free', x, lower, upper)
%   x = hetlearn.estimation.bounds('value', u, lower, upper)
%   d = hetlearn.estimation.bounds('slope', u, lower, upper)       dx/du
%
%   x, u columns; lower, upper columns (-Inf, Inf = no bound). With two bounds u is
%   the logit of the position between them, with one the log of the distance to it,
%   with none u = x. The search for the posterior mode moves in u, so every point it
%   tries is inside the bounds.
%
%   See also hetlearn.estimation.maximize.

two = isfinite(lower) & isfinite(upper);
lo = isfinite(lower) & ~isfinite(upper);
up = ~isfinite(lower) & isfinite(upper);
y = v;
switch cmd
    case 'free'
        r = (v(two) - lower(two))./(upper(two) - lower(two));
        y(two) = log(r) - log1p(-r);
        y(lo) = log(v(lo) - lower(lo));
        y(up) = -log(upper(up) - v(up));
    case 'value'
        y(two) = lower(two) + (upper(two) - lower(two))./(1 + exp(-v(two)));
        y(lo) = lower(lo) + exp(v(lo));
        y(up) = upper(up) - exp(-v(up));
    case 'slope'
        y = ones(size(v));
        p = 1./(1 + exp(-v(two)));
        y(two) = (upper(two) - lower(two)).*p.*(1 - p);
        y(lo) = exp(v(lo));
        y(up) = exp(-v(up));
    otherwise
        error('hetlearn:estimation:bounds', 'Unknown call hetlearn.estimation.bounds(''%s'', ...).', char(cmd));
end
end
