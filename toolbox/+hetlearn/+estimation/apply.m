function opts = apply(opts, par, x)
%APPLY  Write parameter values into an option tree.
%
%   opts = hetlearn.estimation.apply(opts, par, x)
%
%   Inputs
%     opts  options (merged tree or scenario)
%     par   struct array with .name, .kind ('model' | 'option') and .ref
%           (hetlearn.estimation.problem)
%     x     value of each
%
%   Output
%     opts  model parameters as entries of opts.param_values, options at their
%           place in the tree
%
%   See also hetlearn.estimation.problem, hetlearn.at_estimates.

for i = 1:numel(par)
    if strcmp(par(i).kind, 'option')
        opts = subsasgn(opts, par(i).ref, x(i));
    else
        opts.param_values.(par(i).name) = x(i);
    end
end
end
