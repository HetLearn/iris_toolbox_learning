function check_linear(mexpr, const, where, id)
%CHECK_LINEAR  Stop unless an expression is linear (affine) in its variables.
%
%   hetlearn.plm.check_linear(mexpr, const, where, id)
%
%   Inputs
%     mexpr  MATLAB expression in v(1), ..., v(n)
%     const  one entry per v(j): its value when v(j) is a constant, NaN when
%            it is a variable
%     where  text that names the expression in the error message
%     id     error identifier
%
%   The model is loaded as linear, so IRIS would linearise a nonlinear
%   expression without a message. The test compares the expression at two
%   random points with its value at their sum.

const = reshape(const, [], 1);
isVar = isnan(const);
v0 = const;
v0(isVar) = 0;
rs = RandStream('mt19937ar', 'Seed', 20261020);
a = (rand(rs, numel(v0), 1) + 0.5) .* isVar;
b = (rand(rs, numel(v0), 1) - 1.5) .* isVar;
try
    f = str2func(['@(v) ' mexpr]);
    f0 = f(v0);
    fa = f(v0 + a);
    fb = f(v0 + b);
    fab = f(v0 + a + 2 * b);
catch err
    error(id, '%s is not a valid expression: %s', where, err.message);
end
if ~(isscalar(f0) && isfinite(f0) && isfinite(fa) && isfinite(fb) && isfinite(fab))
    error(id, '%s does not evaluate to a finite number.', where);
end
d = abs((fab - f0) - ((fa - f0) + 2 * (fb - f0)));
if d > 1e-9 * max([1, abs(fa), abs(fb), abs(fab)])
    error(id, '%s is not linear in its terms (products or quotients of terms are not allowed).', where);
end
end
