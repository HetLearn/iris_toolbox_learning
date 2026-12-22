function T = compare_estimates(list, varargin)
%COMPARE_ESTIMATES  Marginal likelihoods of several estimations on the same data.
%
%   T = hetlearn.compare_estimates({'id1', 'id2', ...})
%   T = hetlearn.compare_estimates({est1, est2, ...})
%   T = hetlearn.compare_estimates(..., 'results_dir', folder)
%
%   Input
%     list   ids of saved estimations, or outputs of hetlearn.estimate
%
%   Output T, one row per estimation
%     id, expectations, n_params
%     log_likelihood, log_posterior   at the posterior mode
%     laplace, harmonic_mean          log marginal likelihood
%     difference      log marginal likelihood minus the one of the first row (log
%                     Bayes factor): the harmonic mean if every estimation has one,
%                     the Laplace approximation otherwise
%     probability     posterior probability with equal prior probabilities
%   T.Properties.Description names the measure behind the last two columns.
%
%   A marginal likelihood is comparable only over the same observations. An error
%   (hetlearn:compare_estimates:data) is given when the data, the quarters of the
%   likelihood or the presample differ.
%
%   See also hetlearn.estimate, hetlearn.estimation.marginal_likelihood.

root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
ip = inputParser;
ip.addParameter('results_dir', fullfile(root, 'results'));
ip.parse(varargin{:});
if ~iscell(list)
    list = cellstr(list);
end
n = numel(list);
R = cell(1, n);
for i = 1:n
    if isstruct(list{i})
        R{i} = list{i};
    else
        f = fullfile(ip.Results.results_dir, char(list{i}), 'estimation.mat');
        if exist(f, 'file') ~= 2
            error('hetlearn:compare_estimates:none', 'No saved estimation %s.', f);
        end
        L = load(f, 'est');
        R{i} = L.est;
    end
    if ~strcmp(R{i}.data_key, R{1}.data_key)
        error('hetlearn:compare_estimates:data', ['%s and %s do not have the same data, quarters and presample, so their ' ...
            'marginal likelihoods cannot be compared.'], R{1}.id, R{i}.id);
    end
end
g = @(h) cellfun(h, R)';
T = table(cellfun(@(r) r.id, R, 'UniformOutput', false)', cellfun(@(r) r.opts.expectations.mode, R, 'UniformOutput', false)', ...
    g(@(r) height(r.params)), g(@(r) r.mode.log_likelihood), g(@(r) r.mode.log_posterior), g(@(r) r.marginal.laplace), ...
    g(@(r) r.marginal.harmonic_mean), 'VariableNames', {'id', 'expectations', 'n_params', 'log_likelihood', ...
    'log_posterior', 'laplace', 'harmonic_mean'});
v = T.harmonic_mean;
what = 'modified harmonic mean';
if any(~isfinite(v))
    v = T.laplace;
    what = 'Laplace approximation';
end
T.difference = v - v(1);
p = exp(v - max(v));
T.probability = p/sum(p);
T.Properties.Description = ['difference and probability from the ' what];
end
