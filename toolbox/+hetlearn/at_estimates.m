function [cfg, values] = at_estimates(cfg, est, varargin)
%AT_ESTIMATES  A scenario with the estimated parameter values.
%
%   cfg = hetlearn.at_estimates(cfg, est)
%   cfg = hetlearn.at_estimates(cfg, est, 'at', 'mean', 'results_dir', folder)
%   [cfg, values] = hetlearn.at_estimates(...)
%
%   Inputs
%     cfg   scenario to run with hetlearn.run: usually the estimated one with a
%           forecast origin, conditions, ... of its own
%     est   the output of hetlearn.estimate, the id of a saved estimation, or an
%           estimates.csv: its path, or its path in the model's package folder
%   Options
%     'at'           'mode' (default) | 'mean' (posterior mean, needs chains)
%     'results_dir'  where a saved estimation is looked up (default <root>/results)
%
%   Outputs
%     cfg     model parameters go to cfg.param_values, options such as gain.value to
%             their place. history.start and beliefs.init.date, where the scenario
%             leaves them empty, become the first quarter of the estimation's sample
%             and of its likelihood. Everything else stays as it is
%     values  table: name, value
%
%   With history.mode = 'kalman' the run then has the history of the estimation: the
%   same states, beliefs, shares and log likelihood in every quarter of its sample.
%   The exception is an estimation with a data file of its own
%   (estimation.database): hetlearn.run reads the one of the package, so the run has
%   the estimated parameters and another history (warning
%   hetlearn:at_estimates:database).
%
%   The model and the parameters that were not estimated must be those of the
%   estimation (error hetlearn:at_estimates:other otherwise). A csv file does not
%   record them, so they are not checked. Nor does it record the sample: the one of
%   the scenario's own option block estimation is used.
%
%   Example: forecast at the posterior mode
%     cfg = est_ijcb3_learn();                    % has forecast origin and horizon
%     cfg.id = 'my_forecast';
%     res = hetlearn.run(hetlearn.at_estimates(cfg, 'est_ijcb3_learn'));
%     % the estimates kept in the repository instead of results/est_ijcb3_learn/:
%     cfg = hetlearn.at_estimates(cfg, 'estimates/est_ijcb3_learn.csv');
%
%   See also hetlearn.estimate, hetlearn.run.

root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
ip = inputParser;
ip.addParameter('at', 'mode');
ip.addParameter('results_dir', fullfile(root, 'results'));
ip.parse(varargin{:});
at = char(ip.Results.at);
if ~any(strcmp(at, {'mode', 'mean'}))
    error('hetlearn:at_estimates:at', '''at'' must be ''mode'' or ''mean''.');
end
if ischar(est) || isstring(est)
    est = char(est);
    if endsWith(est, '.csv')
        T = readtable(csv_file(cfg, est), 'TextType', 'char', 'Delimiter', ',');
        T.name = cellstr(T.name);
        est = [];
    else
        est = load_estimation(est, ip.Results.results_dir);
        T = est.params;
    end
else
    T = est.params;
end
if ~isempty(est)
    check_same(cfg, est);
end
if ~ismember(at, T.Properties.VariableNames)
    error('hetlearn:at_estimates:mean', 'The estimation has no posterior means: estimation.sampler.draws was 0.');
end
x = T.(at);
par = struct('name', {}, 'kind', {}, 'ref', {});
for i = 1:height(T)
    ref = hetlearn.estimation.option_path(T.name{i});
    kind = 'model';
    if ~isempty(ref)
        kind = 'option';
    end
    par(i) = struct('name', T.name{i}, 'kind', kind, 'ref', ref);
end
cfg = hetlearn.estimation.apply(cfg, par, x);
o = hetlearn.load_options(cfg);
spec = hetlearn.load_spec(o.model);
other_data(o, spec, est);
cfg = same_quarters(cfg, o, spec, est);
values = table(T.name, x, 'VariableNames', {'name', 'value'});
end


% =========================================================================
function est = load_estimation(id, folder)
f = fullfile(folder, id, 'estimation.mat');
if exist(f, 'file') ~= 2
    error('hetlearn:at_estimates:none', 'No saved estimation %s; run hetlearn.estimate on that scenario first.', f);
end
L = load(f, 'est');
est = L.est;
end


function other_data(o, spec, est)
file = o.estimation.database;
if ~isempty(est)
    file = est.opts.estimation.database;
end
if ~isempty(file) && ~strcmp(strrep(char(file), '\', '/'), strrep(char(spec.database), '\', '/'))
    warning('hetlearn:at_estimates:database', ['The estimation read %s and hetlearn.run reads %s: the run has the ' ...
        'estimated parameters, but not the history of the estimation.'], char(file), char(spec.database));
end
end


function cfg = same_quarters(cfg, o, spec, est)
% the filter and learning start in the quarters in which they did in the estimation
if isempty(est)
    [first, ~, t0] = hetlearn.estimation.sample(o, spec);
else
    first = est.sample(1);
    t0 = est.loglik_start;
end
if isempty(o.history.start)
    cfg.history.start = first;
end
if isempty(o.beliefs.init.date)
    cfg.beliefs.init.date = t0;
end
end


function f = csv_file(cfg, f)
% the file as given, or in the package folder of the scenario's model
if exist(f, 'file') == 2
    return
end
o = hetlearn.load_options(cfg);
spec = hetlearn.load_spec(o.model);
g = fullfile(spec.folder, f);
if exist(g, 'file') ~= 2
    error('hetlearn:at_estimates:none', 'No file %s, also not in %s.', f, spec.folder);
end
f = g;
end


function check_same(cfg, est)
o = hetlearn.load_options(cfg);
E = est.opts;
bad = {};
for f = {'model', 'model_params'}
    if ~strcmp(char(o.(f{1})), char(E.(f{1})))
        bad{end+1} = sprintf('%s is ''%s'', in the estimation ''%s''', f{1}, char(o.(f{1})), char(E.(f{1}))); %#ok<AGROW>
    end
end
names = {est.par.name};
a = rmfield(o.param_values, intersect(fieldnames(o.param_values), names));
b = rmfield(E.param_values, intersect(fieldnames(E.param_values), names));
if ~isequal(orderfields(a), orderfields(b))
    bad{end+1} = 'param_values differs in parameters that were not estimated';
end
if ~isempty(bad)
    error('hetlearn:at_estimates:other', 'The scenario is not the one of estimation %s: %s.', est.id, strjoin(bad, '; '));
end
end
