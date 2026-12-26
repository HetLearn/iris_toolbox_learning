function opts = load_options(cfg, master)
%LOAD_OPTIONS  Merge defaults < config/master_options.m < cfg and validate.
%
%   opts = hetlearn.load_options(cfg)
%   opts = hetlearn.load_options(cfg, master)
%
%   Inputs
%     cfg     struct (partial option tree) from a scenario file; may be
%             omitted or empty.
%     master  optional struct used instead of calling master_options() (for
%             tests). When omitted, master_options() is called if it is on
%             the path or in <project root>/config/.
%
%   Output
%     opts    the full merged option tree (same fields as hetlearn.defaults).
%
%   Merge rules
%     - Recursive, field by field. A field that does not exist in the
%       defaults raises an error naming the full path, e.g.
%       'Unknown option "beliefs.plm.defualt"'.
%     - Free-form subtrees are merged without checking names:
%       param_values, beliefs.init.values, beliefs.plm.by_var,
%       beliefs.plm.derived, beliefs.social.by_var, gain.by_var, shares.fixed_n2 (when a struct),
%       shocks.add, report.
%       Replaced as a whole, not merged: conditions (struct array),
%       policy.loss, expectations.types, expectations.transforms,
%       shares.init, shares.fixed.
%     - Strings are converted to char; a char given where a cellstr is
%       expected (expectations.variables other than 'all', shares.master,
%       compare_with, shocks.exclude, report.variables) becomes {char}.
%
%   Validation (errors with identifier hetlearn:options:*)
%     enumerations (expectations.mode, expectations.re_variant,
%     expectations.re_info ('current' | 'lagged'),
%     beliefs.update, beliefs.plm.default, beliefs.init.method,
%     shares.structure, projection.facility ('plm_alm' | 'alm' | 'none'),
%     history.mode, history.re_states ('smoothed' | 'filtered'),
%     shocks.source); gain.rule and switching.rule must name an existing
%     function hetlearn.gain.<rule> / hetlearn.switching.<rule>; numeric
%     ranges (gain.value in (0,1], switching.memory in [0,1),
%     switching.intensity >= 0, shares.init_n2 in [0,1],
%     forecast.horizon positive integer); model_params '' or a valid
%     function name (that the package folder has it is checked by
%     hetlearn.load_model); param_values a struct of finite numbers (the names
%     are checked by hetlearn.load_model); estimation.* types and ranges (the
%     parameter table is checked by hetlearn.estimation.problem);
%     cross-field: 'fixed_shares' needs shares.fixed_n2, 'universal'
%     needs shares.master, 'training_ols' needs beliefs.init.training_range,
%     history.re_states = 'filtered' needs history.mode = 're_smoother'
%     (the inversion is one-sided already); expectations.re_info =
%     'lagged' needs a non-empty learning set and is not supported with
%     policy.mode = 'ramsey' (hetlearn:options:unsupported, DESIGN 19).
%     gain.koz.*: structure 'common' | 'per_variable', error 'rls' |
%     'forecast', mu >= 0, error_scale > 0, Rg0 finite, bounds [lower
%     upper] with 0 < lower <= upper <= 1, gamma0 [] or in (0, 1], master
%     valid names (normalised to a cellstr); with gain.rule = 'koz' the
%     initial gain (gamma0, or gain.value and with 'per_variable' the
%     gain.by_var values) must lie inside the bounds. That master names PLM
%     targets is checked by hetlearn.gain.koz (the model is not known here).
%     gain.decreasing.t0 >= 0 (gain.rule = 'decreasing').
%     conditions: only the fields variable, shock, dates, values, type and
%     reference (another one is an unknown option).
%     beliefs.plm.derived must hold non-empty strings under valid names;
%     beliefs.plm.var.variables a cellstr or 'learning', .lags a positive
%     integer, .constant true/false; default 'var1' with var.variables set
%     is an error. Names and expressions are checked against the model by
%     hetlearn.extend_model / hetlearn.plm.build_system.
%
%   Warnings (hetlearn:options:noEffect): settings that this combination of
%     options never reads, e.g. shares.fixed_n2 with mode 'switching' or the
%     gain of a type that learns with the Kalman filter or by social learning, and a
%     learning mode without learning variables. hetlearn.load_model warns the same way for
%     names in gain.by_var (of all agents or of one type), beliefs.social.by_var and
%     shares.fixed_n2 that are not learned variables.
%
%   Bounded-rationality extensions (the further expectation rules,
%   docs/USER_GUIDE.md section 7; every option defaults to off)
%     expectations.types: a struct array or a cell array of structs,
%     normalized to a 1xN struct array with the fields name, kind, rule, plm,
%     update, gain, base, k (missing ones []); unknown fields, names that are not
%     letters and digits or not unique, an unknown kind ('re' | 'plm' | 'rule' |
%     're_mean' | 'level'), a field that does not belong to the kind, a rule type
%     without a rule, bad rule expressions, a type 'RE' of another kind and an
%     're' type not named RE are errors (hetlearn:options:types); a type's plm and
%     gain are checked like beliefs.plm and gain. A 'level' type needs the name of
%     its level 0 (base) and a whole number k >= 1; level 0 is a type of another
%     kind, without self{-k} terms, and a learned PLM only if it stays stationary
%     (projection.facility = 'plm_alm', or update 'fixed'); level types and
%     expectations.transforms exclude each other.
%     expectations.transforms: normalized the same way (fields kind, types,
%     scope, exclude, value; types [] = 'all', scope [] = 'learning'); kind
%     ('multiplier' | 'diagnostic' | 'myopia_anchoring'), types (names of
%     the population, 'RE' always allowed), scope entries ('x' or
%     'x@<label>') and values by kind are checked
%     (hetlearn:options:transforms). shares.init, shares.fixed: structs by
%     type name (population: the types, or RE and BR when none are given; an
%     unlisted RE type takes share 0), shares in [0, 1] summing to 1;
%     history.mode also 'kalman' (history.re_states must then stay
%     'smoothed', as with 'inversion'), history.kalman.init 'stochastic' |
%     'smoothed'; 'fixed_shares' takes shares.fixed_n2 or shares.fixed (not
%     both). Combinations that are not supported
%     (hetlearn:options:unsupported, naming the options that put the run on
%     the N-type path: expectations.types, expectations.transforms,
%     shares.init or shares.fixed): policy.mode = 'ramsey' and history.mode
%     = 'inversion'. Density forecasts, hetlearn.evaluate and the Kalman
%     history take N types; hetlearn.decompose refuses Kalman results.
%     Options that are no longer supported (switching.costs, .fitness,
%     intensity 'model:<rule>', beliefs.kf.gamma and .s2,
%     gain.decreasing.n0 (the offset is gain.decreasing.t0), the type fields
%     variant, info, variables and cost, the transform kinds 'partial_adjustment'
%     and 'wedge' and the fields profile and factor) raise
%     hetlearn:options:removed; in a merged tree saved by an earlier version they
%     are dropped when they hold their old default (off) values, so saved
%     res.cfg trees still load.
%
%   See also hetlearn.defaults.

if nargin < 1 || isempty(cfg)
    cfg = struct();
end
if ~isstruct(cfg) || ~isscalar(cfg)
    error('hetlearn:options:type', 'cfg must be a scalar struct.');
end

if nargin < 2
    master = call_master();
end
if isempty(master)
    master = struct();
end

opts = hetlearn.defaults();
opts = merge(opts, master, '');
opts = merge(opts, cfg, '');
opts = normalise(opts);
validate(opts);
warn_no_effect(opts);

end


% -------------------------------------------------------------------------
function removed_option(full)
% Options that are no longer supported (the projection facility is the only
% stabilizing device): a helpful error instead of "Unknown option".
proj = {'projection.on_failure', 'projection.max_root', 'projection.method', 'projection.scope'};
swi = {'switching.error_scale', 'switching.error_scale_ref'};
if any(strcmp(full, proj))
    error('hetlearn:options:removed', ['Option "%s" is no longer supported: use projection.facility ' ...
        '(''plm_alm'' | ''alm'' | ''none'').'], full);
elseif any(strcmp(full, swi))
    error('hetlearn:options:removed', ['Option "%s" is no longer supported: switching uses the ' ...
        'unscaled squared errors, and the only stabilizing device is projection.facility ' ...
        '(''plm_alm'' | ''alm'' | ''none'').'], full);
end
end


function drop = removed_br_option(full, val)
% Bounded-rationality options that are no longer supported (only the machinery of the thirteen further
% expectation rules stays). A merged tree saved by an earlier version (res.cfg) holds them at their
% old defaults: those are dropped (drop = true). Any other value is an error naming the option.
old = struct('switching_costs', [], 'switching_fitness', 'normalized', ...
    'beliefs_kf_gamma', [], 'beliefs_kf_s2', 're_moments', 'gain_decreasing_n0', 1);
key = strrep(full, '.', '_');
drop = false;
if ~isfield(old, key)
    return
end
if isequal(val, old.(key))
    drop = true;
    return
end
error('hetlearn:options:removed', ['Option "%s" is no longer supported. Switching has no costs. Fitness that adds up ' ...
    'past errors, U = memory*U - error^2, with an intensity beta gives the same shares as switching.intensity = ' ...
    'beta/(1 - switching.memory). The Kalman filter (beliefs.update = ''kf'') takes beliefs.kf.rho, .sigma_v, .sigma_0 ' ...
    'and .errors. The decreasing gain takes gain.decreasing.t0, with the gain 1/(t0 + k + 1) in the k-th update.'], full);
end


% -------------------------------------------------------------------------
function m = call_master()
m = struct();
if isempty(which('master_options'))
    here = fileparts(mfilename('fullpath'));      % toolbox/+hetlearn
    root = fileparts(fileparts(here));             % project root
    cfgDir = fullfile(root, 'config');
    if exist(fullfile(cfgDir, 'master_options.m'), 'file') == 2
        addpath(cfgDir);
    else
        return
    end
end
m = master_options();
if ~isstruct(m)
    error('hetlearn:options:type', 'master_options() must return a struct.');
end
end


% -------------------------------------------------------------------------
function base = merge(base, over, path)
% Recursive merge with name checking.
FREE = {'param_values', 'beliefs.init.values', 'beliefs.plm.by_var', 'beliefs.plm.derived', 'beliefs.social.by_var', 'gain.by_var', ...
    'shares.fixed_n2', 'shocks.add', 'report'};
REPLACE = {'conditions', 'policy.loss', ...
    'expectations.types', 'expectations.transforms', 'shares.init', 'shares.fixed'};   % BR options
if ~isstruct(over) || ~isscalar(over)
    error('hetlearn:options:type', 'Option "%s" must be a scalar struct.', strip_path(path));
end
f = fieldnames(over);
for i = 1:numel(f)
    name = f{i};
    full = [path '.' name];
    full = full(2:end);   % drop the leading '.'
    val = over.(name);
    if ~isfield(base, name)
        if removed_br_option(full, val)
            continue        % no longer supported, at its old default (a merged tree saved by an earlier version)
        end
        removed_option(full);
        error('hetlearn:options:unknown', 'Unknown option "%s".', full);
    end
    if any(strcmp(full, REPLACE))
        base.(name) = val;
    elseif any(strcmp(full, FREE))
        if isstruct(val) && isscalar(val) && isstruct(base.(name)) && isscalar(base.(name))
            base.(name) = merge_free(base.(name), val);
        else
            base.(name) = val;
        end
    elseif isstruct(base.(name)) && isscalar(base.(name))
        if ~(isstruct(val) && isscalar(val))
            error('hetlearn:options:type', ...
                'Option "%s" is a group of options and must be a struct.', full);
        end
        base.(name) = merge(base.(name), val, ['.' full]);
    else
        base.(name) = val;
    end
end
end


function s = strip_path(p)
if isempty(p)
    s = '<root>';
elseif p(1) == '.'
    s = p(2:end);
else
    s = p;
end
end


% -------------------------------------------------------------------------
function base = merge_free(base, over)
% Merge without name checks (free-form subtrees).
f = fieldnames(over);
for i = 1:numel(f)
    v = over.(f{i});
    if isfield(base, f{i}) && isstruct(v) && isscalar(v) ...
            && isstruct(base.(f{i})) && isscalar(base.(f{i}))
        base.(f{i}) = merge_free(base.(f{i}), v);
    else
        base.(f{i}) = v;
    end
end
end


% -------------------------------------------------------------------------
function o = normalise(o)
o.id = tochar(o.id, 'id');
o.title = tochar(o.title, 'title');
o.description = tochar(o.description, 'description');
o.model = tochar(o.model, 'model');
o.model_params = tochar(o.model_params, 'model_params');
o.expectations.mode = tochar(o.expectations.mode, 'expectations.mode');
o.expectations.re_variant = tochar(o.expectations.re_variant, 'expectations.re_variant');
o.expectations.re_info = tochar(o.expectations.re_info, 'expectations.re_info');
v = o.expectations.variables;
if isstring(v), v = cellstr(v); end
if ischar(v)
    if ~strcmpi(v, 'all')
        v = {v};
    else
        v = 'all';
    end
end
o.expectations.variables = v;
o.beliefs.update = tochar(o.beliefs.update, 'beliefs.update');
o.beliefs.info = tochar(o.beliefs.info, 'beliefs.info');
o.beliefs.kf.errors = tochar(o.beliefs.kf.errors, 'beliefs.kf.errors');
o.beliefs.social.unit = tochar(o.beliefs.social.unit, 'beliefs.social.unit');
o.beliefs.social.coefficients = tochar(o.beliefs.social.coefficients, 'beliefs.social.coefficients');
if ischar(o.beliefs.plm.default) || isstring(o.beliefs.plm.default)
    o.beliefs.plm.default = char(o.beliefs.plm.default);
end
if isstruct(o.beliefs.plm.derived) && isscalar(o.beliefs.plm.derived)
    df = fieldnames(o.beliefs.plm.derived);
    for i = 1:numel(df)
        if isstring(o.beliefs.plm.derived.(df{i})) && isscalar(o.beliefs.plm.derived.(df{i}))
            o.beliefs.plm.derived.(df{i}) = char(o.beliefs.plm.derived.(df{i}));
        end
    end
end
vv = o.beliefs.plm.var.variables;
if isstring(vv), vv = cellstr(vv); end
if ischar(vv) && ~strcmpi(vv, 'learning')
    if isempty(vv), vv = {}; else, vv = {vv}; end
end
if ischar(vv), vv = 'learning'; elseif iscell(vv), vv = reshape(vv, 1, []); end
o.beliefs.plm.var.variables = vv;
o.beliefs.init.method = tochar(o.beliefs.init.method, 'beliefs.init.method');
o.gain.rule = tochar(o.gain.rule, 'gain.rule');
o.gain.koz.structure = tochar(o.gain.koz.structure, 'gain.koz.structure');
o.gain.koz.error = tochar(o.gain.koz.error, 'gain.koz.error');
o.gain.koz.master = tocell(o.gain.koz.master, 'gain.koz.master');
o.shares.structure = tochar(o.shares.structure, 'shares.structure');
o.shares.master = tocell(o.shares.master, 'shares.master');
o.switching.rule = tochar(o.switching.rule, 'switching.rule');
o.projection.facility = tochar(o.projection.facility, 'projection.facility');
o.history.mode = tochar(o.history.mode, 'history.mode');
o.history.re_states = tochar(o.history.re_states, 'history.re_states');
o.history.inversion.shocks = tocell(o.history.inversion.shocks, 'history.inversion.shocks');
o.engine.step = tochar(o.engine.step, 'engine.step');
o.engine.conditions_weighting = tochar(o.engine.conditions_weighting, 'engine.conditions_weighting');
o.shocks.source = tochar(o.shocks.source, 'shocks.source');
o.shocks.exclude = tocell(o.shocks.exclude, 'shocks.exclude');
o.density.shocks = tocell(o.density.shocks, 'density.shocks');
o.density.sigma = tochar(o.density.sigma, 'density.sigma');
o.density.method = tochar(o.density.method, 'density.method');
o.policy.mode = tochar(o.policy.mode, 'policy.mode');
o.policy.type = tochar(o.policy.type, 'policy.type');
o.compare_with = tocell(o.compare_with, 'compare_with');
o.estimation.database = tochar(o.estimation.database, 'estimation.database');
if isfield(o.report, 'variables')
    o.report.variables = tocell(o.report.variables, 'report.variables');
end
% bounded-rationality extensions (the further expectation rules)
o.switching.performance = tochar(o.switching.performance, 'switching.performance');
if isstring(o.switching.intensity) && isscalar(o.switching.intensity)
    o.switching.intensity = char(o.switching.intensity);
end
o.history.kalman.init = tochar(o.history.kalman.init, 'history.kalman.init');
o.expectations.types = normalise_types(o.expectations.types);
o.expectations.transforms = normalise_transforms(o.expectations.transforms);
end


% -------------------------------------------------------------------------
function T = normalise_types(T)
% expectations.types: -> 1xN struct array with the fields F. The fields that are no longer supported
% are dropped when empty (a merged tree saved by an earlier version has them at []), an error otherwise.
F = {'name', 'kind', 'rule', 'plm', 'update', 'gain', 'base', 'k'};
OLD = {'variant', 'info', 'variables', 'cost'};
T = drop_removed_fields(T, OLD, 'expectations.types', 'the per-type fields variant, info, variables and cost');
T = struct_list(T, F, 'expectations.types', 'hetlearn:options:types');
for i = 1:numel(T)
    for f = {'name', 'kind', 'rule', 'plm', 'update', 'base'}
        if isstring(T(i).(f{1})) && isscalar(T(i).(f{1}))
            T(i).(f{1}) = char(T(i).(f{1}));
        end
    end
end
end


function X = normalise_transforms(X)
% expectations.transforms: -> 1xN struct array, defaults filled in. The fields that are no longer
% supported are dropped at their old defaults (profile [] or 'geometric', factor []),
% an error otherwise.
F = {'kind', 'types', 'scope', 'exclude', 'value'};
X = drop_old_profile(X);
X = drop_removed_fields(X, {'factor'}, 'expectations.transforms', ...
    'the transform kinds ''partial_adjustment'' and ''wedge'' and the fields profile and factor');
X = struct_list(X, F, 'expectations.transforms', 'hetlearn:options:transforms');
for i = 1:numel(X)
    if isstring(X(i).kind) && isscalar(X(i).kind)
        X(i).kind = char(X(i).kind);
    end
    X(i).types = all_or_cell(X(i).types, 'all', {'all'});
    X(i).scope = all_or_cell(X(i).scope, 'learning', {'learning', 'all'});
    X(i).exclude = cell_or_empty(X(i).exclude);
    if isempty(X(i).exclude)
        X(i).exclude = {};
    end
end
end


function X = drop_old_profile(X)
% the multiplier profile (no longer supported): [] or 'geometric' is dropped, 'flat' and 'hyperbolic' are errors
C = struct_cells(X);
if isempty(C)
    return
end
for i = 1:numel(C)
    if ~isfield(C{i}, 'profile')
        continue
    end
    pr = C{i}.profile;
    if ~(isempty(pr) || ((ischar(pr) || isstring(pr)) && strcmp(char(pr), 'geometric')))
        error('hetlearn:options:removed', ['Option "expectations.transforms(%d).profile" = ''%s'' is not supported: ' ...
            'a multiplier is m^h, the geometric profile.'], i, char(pr));
    end
    C{i} = rmfield(C{i}, 'profile');
end
X = back_to_input(X, C);
end


function X = drop_removed_fields(X, OLD, name, what)
% fields that are no longer supported: dropped when empty, an error when one holds a value
C = struct_cells(X);
if isempty(C)
    return
end
for i = 1:numel(C)
    f = intersect(fieldnames(C{i}), OLD);
    for j = 1:numel(f)
        if ~isempty(C{i}.(f{j}))
            error('hetlearn:options:removed', ['Option "%s(%d).%s" is no longer supported ' ...
                '(also unsupported: %s).'], name, i, f{j}, what);
        end
    end
    C{i} = rmfield(C{i}, f);
end
X = back_to_input(X, C);
end


function C = struct_cells(X)
% the elements of a struct array or of a cell array of scalar structs; {} for anything else (struct_list
% then reports the type error) or an empty input
C = {};
if isempty(X)
    return
end
if isstruct(X)
    C = num2cell(reshape(X, 1, []));
elseif iscell(X) && all(cellfun(@(c) isstruct(c) && isscalar(c), X(:)))
    C = reshape(X, 1, []);
end
end


function X = back_to_input(X, C)
% the cleaned elements in the input's form (a cell array stays one: its structs may differ in fields)
if iscell(X)
    X = C;
else
    X = [C{:}];
end
end


function S = struct_list(X, F, name, id)
% a struct array or a cell array of scalar structs -> 1xN struct array with fields F (missing = []);
% empty -> the 0x0 struct array of hetlearn.defaults
S = repmat(cell2struct(cell(numel(F), 1), F, 1), 0, 0);
if isempty(X)
    return
end
if isstruct(X)
    C = num2cell(reshape(X, 1, []));
elseif iscell(X) && all(cellfun(@(c) isstruct(c) && isscalar(c), X(:)))
    C = reshape(X, 1, []);
else
    error(id, 'Option "%s" must be a struct array or a cell array of structs.', name);
end
S = repmat(cell2struct(cell(numel(F), 1), F, 1), 1, numel(C));
for i = 1:numel(C)
    f = fieldnames(C{i});
    bad = setdiff(f, F);
    if ~isempty(bad)
        error(id, 'Unknown field(s) in option "%s(%d)": %s (fields: %s).', name, i, ...
            strjoin(bad', ', '), strjoin(F, ', '));
    end
    for j = 1:numel(f)
        S(i).(f{j}) = C{i}.(f{j});
    end
end
end


function v = cell_or_empty(v)
% [] or a cellstr row; char -> {char}; strings -> cellstr; {} -> []
if isstring(v)
    v = cellstr(v);
end
if ischar(v) && ~isempty(v)
    v = {v};
end
if isempty(v)
    v = [];
elseif iscell(v)
    v = reshape(v, 1, []);
end
end


function v = all_or_cell(v, dflt, words)
% [] -> dflt; one of words stays char; another char -> {char}; strings -> char or cellstr
if isstring(v)
    if isscalar(v)
        v = char(v);
    else
        v = cellstr(v);
    end
end
if isempty(v)
    v = dflt;
elseif ischar(v) && ~any(strcmp(v, words))
    v = {v};
elseif iscell(v)
    v = reshape(v, 1, []);
end
end


function c = tochar(c, name)
if isstring(c) && isscalar(c)
    c = char(c);
end
if ~(ischar(c) && (isrow(c) || isempty(c)))
    error('hetlearn:options:type', 'Option "%s" must be a character string.', name);
end
end


function c = tocell(c, name)
if isstring(c), c = cellstr(c); end
if ischar(c)
    if isempty(c), c = {}; else, c = {c}; end
end
if isempty(c) && ~iscell(c), c = {}; end
if ~iscellstr(c)
    error('hetlearn:options:type', 'Option "%s" must be a cellstr.', name);
end
c = reshape(c, 1, []);
end


% -------------------------------------------------------------------------
function validate(o)
if ~isempty(o.model_params) && ~isvarname(o.model_params)
    error('hetlearn:options:value', ['Option "model_params" = ''%s'' must be '''' (the package''s ' ...
        'spec.params) or the name of a parameter function in the model package.'], o.model_params);
end
validate_param_values(o.param_values);
enum(o.expectations.mode, {'rational', 'learning', 'fixed_shares', 'switching'}, 'expectations.mode');
enum(o.expectations.re_variant, {'model_consistent', 'anchored'}, 'expectations.re_variant');
enum(o.expectations.re_info, {'current', 'lagged'}, 'expectations.re_info');
v = o.expectations.variables;
if ~(iscellstr(v) || (ischar(v) && strcmpi(v, 'all')))
    error('hetlearn:options:type', ...
        'Option "expectations.variables" must be a cellstr or ''all''.');
end
if strcmp(o.expectations.re_info, 'lagged')
    % DESIGN 19: only the learning set's RE expectations are dated t-1, so an empty set
    % would leave the option without effect (an error rather than a silently ignored option)
    if iscell(v) && isempty(v)
        error('hetlearn:options:value', ['expectations.re_info = ''lagged'' dates the RE expectations ' ...
            'of the learning set (expectations.variables) at t-1; the learning set is empty.']);
    end
    if strcmp(o.policy.mode, 'ramsey')
        error('hetlearn:options:unsupported', ['expectations.re_info = ''lagged'' with policy.mode = ' ...
            '''ramsey'' is not supported: the Ramsey plan with predetermined RE expectations has not been ' ...
            'derived or tested (DESIGN 19). Use policy.mode = ''rule'' or re_info = ''current''.']);
    end
end
enum(o.beliefs.update, {'rls', 'sac', 'kf', 'social', 'fixed'}, 'beliefs.update');
num(o.beliefs.kf.rho, @(x) x >= 0 && x <= 1, 'beliefs.kf.rho', 'in [0, 1]');
num(o.beliefs.kf.sigma_v, @(x) x >= 0 && isfinite(x), 'beliefs.kf.sigma_v', '>= 0');
num(o.beliefs.kf.sigma_0, @(x) x > 0 && isfinite(x), 'beliefs.kf.sigma_0', '> 0');
enum(o.beliefs.kf.errors, {'joint', 'separate'}, 'beliefs.kf.errors');
validate_social(o.beliefs.social);
enum(o.beliefs.info, {'lagged', 'current'}, 'beliefs.info');
validate_plm(o.beliefs.plm);
enum(o.beliefs.init.method, {'re_moments', 'equilibrium', 'training_ols', 'presample', 'user'}, 'beliefs.init.method');
if strcmp(o.beliefs.init.method, 'training_ols') && isempty(o.beliefs.init.training_range)
    error('hetlearn:options:missing', ...
        'beliefs.init.method = ''training_ols'' needs beliefs.init.training_range.');
end
if ~isstruct(o.beliefs.init.values)
    error('hetlearn:options:type', 'Option "beliefs.init.values" must be a struct.');
end
fn(o.gain.rule, 'gain');
num(o.gain.value, @(x) x > 0 && x <= 1, 'gain.value', 'in (0, 1]');
if ~isstruct(o.gain.by_var)
    error('hetlearn:options:type', 'Option "gain.by_var" must be a struct.');
end
gv = struct2cell(o.gain.by_var);
for i = 1:numel(gv)
    num(gv{i}, @(x) x > 0 && x <= 1, 'gain.by_var.<x>', 'in (0, 1]');
end
validate_gain(o);
enum(o.shares.structure, {'per_variable', 'universal'}, 'shares.structure');
if strcmp(o.shares.structure, 'universal') && isempty(o.shares.master)
    error('hetlearn:options:missing', ...
        'shares.structure = ''universal'' needs shares.master.');
end
num(o.shares.init_n2, @(x) x >= 0 && x <= 1, 'shares.init_n2', 'in [0, 1]');
f2 = o.shares.fixed_n2;
if strcmp(o.expectations.mode, 'fixed_shares') && isempty(f2) && isempty(o.shares.fixed)
    error('hetlearn:options:missing', ...
        'expectations.mode = ''fixed_shares'' needs shares.fixed_n2 (or, with N types, shares.fixed).');
end
if ~isempty(f2) && ~isempty(o.shares.fixed)
    error('hetlearn:options:value', ['Options "shares.fixed_n2" and "shares.fixed" are both set; use one ' ...
        '(fixed_n2 is the two-type shorthand of shares.fixed).']);
end
if ~isempty(f2)
    if isnumeric(f2)
        num(f2, @(x) x >= 0 && x <= 1, 'shares.fixed_n2', 'in [0, 1]');
    elseif isstruct(f2)
        c = struct2cell(f2);
        for i = 1:numel(c)
            num(c{i}, @(x) x >= 0 && x <= 1, 'shares.fixed_n2.<x>', 'in [0, 1]');
        end
    else
        error('hetlearn:options:type', ...
            'Option "shares.fixed_n2" must be a scalar or a struct by variable.');
    end
end
fn(o.switching.rule, 'switching');
if ischar(o.switching.intensity)
    error('hetlearn:options:removed', ['switching.intensity = ''%s'': model-implied intensities ' ...
        '(''model:<rule>'') are not supported; give a number >= 0.'], ...
        o.switching.intensity);
end
num(o.switching.intensity, @(x) x >= 0, 'switching.intensity', '>= 0');
num(o.switching.memory, @(x) x >= 0 && x < 1, 'switching.memory', 'in [0, 1)');
num(o.switching.inertia, @(x) x >= 0 && x < 1, 'switching.inertia', 'in [0, 1)');
enum(o.switching.performance, {'squared_error', 'score'}, 'switching.performance');
num(o.switching.bayes.forgetting, @(x) x > 0 && x <= 1, 'switching.bayes.forgetting', 'in (0, 1]');
num(o.switching.bayes.prior_obs, @(x) x > 0 && isfinite(x), 'switching.bayes.prior_obs', '> 0');
enum(o.projection.facility, {'plm_alm', 'alm', 'none'}, 'projection.facility');
if ~(islogical(o.history.learn) || isnumeric(o.history.learn)) || ~isscalar(o.history.learn)
    error('hetlearn:options:type', 'Option "history.learn" must be true or false.');
end
if strcmp(o.history.mode, 'hetero_filter')
    error('hetlearn:options:notImplemented', ['history.mode = ''hetero_filter'' is a planned hook and is ' ...
        'not implemented: the Kalman history of the heterogeneous-expectations model is history.mode = ' ...
        '''kalman''.']);
end
enum(o.history.mode, {'re_smoother', 'inversion', 'kalman'}, 'history.mode');
enum(o.history.re_states, {'smoothed', 'filtered'}, 'history.re_states');
if strcmp(o.history.re_states, 'filtered') && strcmp(o.history.mode, 'inversion')
    % an error rather than a silently ignored option: the run would equal the 'smoothed' one
    error('hetlearn:options:value', ['history.re_states = ''filtered'' applies to history.mode = ' ...
        '''re_smoother'' only. The inversion is one-sided by construction (period t uses data up to t); ' ...
        'leave history.re_states at ''smoothed'' there.']);
end
if strcmp(o.history.re_states, 'filtered') && strcmp(o.history.mode, 'kalman')
    error('hetlearn:options:value', ['history.re_states = ''filtered'' applies to history.mode = ' ...
        '''re_smoother'' only. The Kalman history is one-sided by construction (forecasts from the ' ...
        'predicted and filtered states of the ALM); leave history.re_states at ''smoothed'' there.']);
end
enum(o.history.kalman.init, {'stochastic', 'smoothed'}, 'history.kalman.init');
enum(o.engine.step, {'fast', 'iris'}, 'engine.step');
enum(o.engine.conditions_weighting, {'std', 'none'}, 'engine.conditions_weighting');
enum(o.shocks.source, {'none', 'smoothed'}, 'shocks.source');
validate_density(o);
validate_policy(o);
validate_estimation(o.estimation);
flag(o.density.demean, 'density.demean');
if ~iscell(o.shocks.add)
    error('hetlearn:options:type', 'Option "shocks.add" must be a cell array {{name, dates, values}, ...}.');
end
num(o.forecast.horizon, @(x) x >= 1 && x == round(x), 'forecast.horizon', 'a positive integer');
if ~isstruct(o.conditions)
    error('hetlearn:options:type', 'Option "conditions" must be a struct array.');
end
known = {'variable', 'shock', 'dates', 'values', 'type', 'reference'};
bad = setdiff(fieldnames(o.conditions), known);
if ~isempty(bad)
    error('hetlearn:options:unknown', 'Unknown field(s) in option "conditions": %s (fields: %s).', ...
        strjoin(bad', ', '), strjoin(known, ', '));
end
% bounded-rationality extensions (the further expectation rules)
validate_types(o);
validate_transforms(o);
validate_by_type(o);
validate_ntype_stages(o);
end


% -------------------------------------------------------------------------
function validate_plm(p)
% beliefs.plm, also as one agent type uses it (check_type_plm)
d = p.default;
if ~ischar(d)
    error('hetlearn:options:type', 'Option "beliefs.plm.default" must be a shorthand string.');
end
enum(d, {'ar1', 'ar2', 'ar1_noconst', 'var1'}, 'beliefs.plm.default');
if ~isstruct(p.by_var)
    error('hetlearn:options:type', 'Option "beliefs.plm.by_var" must be a struct.');
end
dv = p.derived;
if ~isstruct(dv) || ~isscalar(dv)
    error('hetlearn:options:type', 'Option "beliefs.plm.derived" must be a struct of strings.');
end
df = fieldnames(dv);
for i = 1:numel(df)
    if ~(ischar(dv.(df{i})) && isrow(dv.(df{i})) && ~isempty(strtrim(dv.(df{i}))))
        error('hetlearn:options:type', ...
            'Option "beliefs.plm.derived.%s" must be a non-empty string (a linear expression).', df{i});
    end
end
pv = p.var;
if ~(iscellstr(pv.variables) || (ischar(pv.variables) && strcmpi(pv.variables, 'learning')))
    error('hetlearn:options:type', ...
        'Option "beliefs.plm.var.variables" must be a cellstr or ''learning''.');
end
num(pv.lags, @(x) x >= 1 && x == round(x), 'beliefs.plm.var.lags', 'a positive integer');
if ~((islogical(pv.constant) || isnumeric(pv.constant)) && isscalar(pv.constant))
    error('hetlearn:options:type', 'Option "beliefs.plm.var.constant" must be true or false.');
end
if strcmp(d, 'var1') && ~isempty(pv.variables)
    error('hetlearn:options:value', ['Options "beliefs.plm.default" = ''var1'' and ' ...
        '"beliefs.plm.var.variables" are both set; use one of them.']);
end
end


% -------------------------------------------------------------------------
function warn_no_effect(o)
% settings that the other options leave unread; a 'rational' run reads no learning option at all, so
% those are not reported there
c = {};
mode = o.expectations.mode;
if ~strcmp(mode, 'rational')
    if isempty(o.expectations.variables)
        c{end+1} = sprintf(['expectations.mode = ''%s'' with no learning variable (expectations.variables is ' ...
            'empty) gives the rational expectations run'], mode);
    end
    if ~strcmp(o.beliefs.init.method, 'user') && ~isempty(fieldnames(o.beliefs.init.values))
        c{end+1} = sprintf(['beliefs.init.values is read with beliefs.init.method = ''user'' only ' ...
            '(it is ''%s'')'], o.beliefs.init.method);
    end
    for f = {'fixed_n2', 'fixed'}
        if ~strcmp(mode, 'fixed_shares') && ~isempty(o.shares.(f{1}))
            c{end+1} = sprintf(['shares.%s is read with expectations.mode = ''fixed_shares'' only ' ...
                '(it is ''%s'')'], f{1}, mode); %#ok<AGROW>
        end
    end
    if strcmp(o.shares.structure, 'per_variable') && ~isempty(o.shares.master)
        c{end+1} = 'shares.master is read with shares.structure = ''universal'' only';
    end
    if strcmp(o.gain.rule, 'decreasing') && ~isempty(fieldnames(o.gain.by_var))
        c{end+1} = 'gain.by_var is not read by gain.rule = ''decreasing''';
    end
    d = hetlearn.defaults();
    bayes = strcmp(o.switching.rule, 'bayes');
    if bayes && (o.switching.inertia ~= 0 || ~strcmp(o.switching.performance, 'squared_error'))
        c{end+1} = 'switching.inertia and switching.performance are not read by switching.rule = ''bayes''';
    end
    if ~bayes && ~isequal(o.switching.bayes, d.switching.bayes)
        c{end+1} = sprintf('switching.bayes is read with switching.rule = ''bayes'' only (it is ''%s'')', o.switching.rule);
    end
    T = o.expectations.types;
    how = {o.beliefs.update};
    if ~isempty(T)
        how = [how, {T.update}];
    end
    if ~any(strcmp(how, 'kf')) && ~isequal(o.beliefs.kf, d.beliefs.kf)
        c{end+1} = sprintf('beliefs.kf is read with beliefs.update = ''kf'' only (it is ''%s'')', o.beliefs.update);
    end
    if ~any(strcmp(how, 'social')) && ~isequal(o.beliefs.social, d.beliefs.social)
        c{end+1} = sprintf('beliefs.social is read with beliefs.update = ''social'' only (it is ''%s'')', o.beliefs.update);
    end
    for i = 1:numel(T)
        if isempty(T(i).gain)
            continue
        end
        u = T(i).update;
        if isempty(u)
            u = o.beliefs.update;
        end
        q = hetlearn.agent_types('gain', o.gain, T(i).gain);
        if any(strcmp(u, {'kf', 'social', 'fixed'}))
            c{end+1} = sprintf('the gain of type %s is not read by its update ''%s''', T(i).name, char(u)); %#ok<AGROW>
        elseif strcmp(q.rule, 'decreasing') && any(isfield(T(i).gain, {'value', 'by_var'}))
            c{end+1} = sprintf('the gain of type %s has the rule ''decreasing'', which does not read value and by_var', ...
                T(i).name); %#ok<AGROW>
        end
    end
    if ~isempty(T) && isempty(o.shares.init) && o.shares.init_n2 ~= d.shares.init_n2
        A = hetlearn.agent_types(o);
        if ~A.default_pair
            c{end+1} = ['shares.init_n2 is read for the two types RE and BR only; other types start with equal shares, or ' ...
                'with those of shares.init'];
        end
    end
end
if strcmp(o.shocks.source, 'none') && ~(isempty(o.shocks.range) && isempty(o.shocks.exclude))
    c{end+1} = 'shocks.range and shocks.exclude are read with shocks.source = ''smoothed'' only';
end
for i = 1:numel(c)
    warning('hetlearn:options:noEffect', '%s.', c{i});
end
end


% -------------------------------------------------------------------------
function validate_ntype_stages(o)
% Stages that do not take the N-type engine path (docs/USER_GUIDE.md section 7.8):
% policy.mode = 'ramsey' and history.mode = 'inversion' with N agent types, forecast transforms,
% shares.init or shares.fixed stop here, naming the options involved
if ~(strcmp(o.policy.mode, 'ramsey') || strcmp(o.history.mode, 'inversion'))
    return
end
A = hetlearn.agent_types(o);
if ~A.engine
    return
end
c = {};
if ~isempty(o.expectations.types)
    c{end+1} = 'N agent types (expectations.types)';
end
if ~isempty(o.expectations.transforms)
    c{end+1} = 'forecast transforms (expectations.transforms)';
end
if isempty(c)
    c{end+1} = ['shares.init, shares.fixed, switching.inertia, switching.performance = ''score'' or ' ...
        'switching.rule = ''bayes'', which take the N-type engine path'];
end
what = strjoin(c, ' and ');
if strcmp(o.policy.mode, 'ramsey')
    error('hetlearn:options:unsupported', ['policy.mode = ''ramsey'' with %s is not supported: the Ramsey wrap ' ...
        'of the N-type model and its rule model have not been built. ' ...
        'Use policy.mode = ''rule''.'], what);
end
error('hetlearn:options:unsupported', ['history.mode = ''inversion'' with %s is not supported: the inversion ' ...
    'reads the two-type forecasts from the model. Use history.mode = ' ...
    '''re_smoother'' or ''kalman''.'], what);
end


% -------------------------------------------------------------------------
function validate_types(o)
% expectations.types; model-dependent checks (forward-looking variables, mode semantics) are left to
% the engine. Every type takes its information set from the global options, and its PLM, update and
% gain unless it has its own
T = o.expectations.types;
if isempty(T)
    return
end
ID = 'hetlearn:options:types';
kinds = {'re', 'plm', 'rule', 're_mean', 'level'};
applies = struct('re', {{}}, 'plm', {{'plm', 'update', 'gain'}}, 'rule', {{'rule', 'update', 'gain'}}, ...
    're_mean', {{'update', 'gain'}}, 'level', {{'base', 'k'}});
optional = {'rule', 'plm', 'update', 'gain', 'base', 'k'};
names = cell(1, numel(T));
for i = 1:numel(T)
    t = T(i);
    if ~(ischar(t.name) && ~isempty(regexp(t.name, '^[A-Za-z][A-Za-z0-9]*$', 'once')))
        error(ID, 'Option "expectations.types(%d).name" must be letters and digits, starting with a letter.', i);
    end
    names{i} = t.name;
end
dup = unique(names(cellfun(@(n) sum(strcmp(names, n)) > 1, names)));
if ~isempty(dup)
    error(ID, 'Option "expectations.types": type names must be unique; repeated: %s.', strjoin(dup, ', '));
end
for i = 1:numel(T)
    t = T(i);
    p = sprintf('expectations.types(%d) (''%s'')', i, t.name);
    if ~(ischar(t.kind) && any(strcmp(t.kind, kinds)))
        error(ID, 'Option "%s.kind" must be one of: %s.', p, strjoin(kinds, ', '));
    end
    if strcmp(t.name, 'RE') && ~strcmp(t.kind, 're')
        error(ID, ['Option "%s": the type named RE is the always-generated RE type and must be of kind ''re'' ' ...
            '(name the other type differently).'], p);
    end
    if strcmp(t.kind, 're') && ~strcmp(t.name, 'RE')
        error(ID, ['Option "%s": kind ''re'' is the RE type, named RE; a second RE type is ' ...
            'not supported.'], p);
    end
    given = optional(cellfun(@(f) ~isempty(t.(f)), optional));
    bad = setdiff(given, applies.(t.kind));
    if ~isempty(bad)
        error(ID, 'Option "%s": field(s) %s do not apply to kind ''%s''.', p, strjoin(bad, ', '), t.kind);
    end
    if strcmp(t.kind, 'rule')
        check_rule(t.rule, [p '.rule'], ID);
        if ~uses_mean(t.rule) && ~(isempty(t.update) && isempty(t.gain))
            error(ID, 'Option "%s": update and gain are those of the term mean, which the rule does not have.', p);
        end
    end
    if strcmp(t.kind, 'level')
        check_level(o, T, t, p, ID);
    end
    if ~isempty(t.update)
        ups = {'rls', 'kf', 'social', 'fixed'};
        if strcmp(t.kind, 'plm')
            ups = {'rls', 'sac', 'kf', 'social', 'fixed'};
        end
        if ~(ischar(t.update) && any(strcmp(t.update, ups)))
            error(ID, 'Option "%s.update" must be one of: %s.', p, strjoin(ups, ', '));
        end
    end
    if ~isempty(t.plm)
        check_type_plm(o, t.plm, [p '.plm'], ID);
    end
    if ~isempty(t.gain)
        check_type_gain(o, t.gain, [p '.gain'], ID);
    end
end
end


function check_level(o, T, t, p, ID)
% a level-k type: its level 0 and its level
if ~(isnumeric(t.k) && isscalar(t.k) && isreal(t.k) && isfinite(t.k) && t.k >= 1 && t.k == round(t.k))
    error(ID, 'Option "%s.k" must be the level, a whole number of 1 or more.', p);
end
j = find(strcmp({T.name}, t.base), 1);
if ~ischar(t.base) || isempty(t.base) || isempty(j) && ~strcmp(t.base, 'RE')
    error(ID, 'Option "%s.base" must be the name of the agent type that is level 0.', p);
end
if ~isempty(o.expectations.transforms)
    error('hetlearn:options:unsupported', ['Option "%s": level-k types with expectations.transforms are not supported (a ' ...
        'level-k agent would have to know the transform of the level below).'], p);
end
if isempty(j)
    return
end
b = T(j);
switch char(b.kind)
    case 'level'
        error(ID, ['Option "%s.base": %s is itself a level-k type. Every level counts from level 0, a type of another ' ...
            'kind.'], p, b.name);
    case 'rule'
        if uses_term(b.rule, 'self')
            error(ID, ['Option "%s.base": the rule of %s uses its own earlier forecasts (self), which level 0 cannot. ' ...
                'Adaptive expectations about a level are the rule ''mean'' with a constant gain.'], p, b.name);
        end
    case 'plm'
        u = b.update;
        if isempty(u)
            u = o.beliefs.update;
        end
        if ~(strcmp(u, 'fixed') || strcmp(o.projection.facility, 'plm_alm'))
            error('hetlearn:options:unsupported', ['Option "%s.base": %s learns its PLM (update ''%s''), and ' ...
                'projection.facility = ''%s'' lets the PLM become explosive; every level above would build on an explosive ' ...
                'forecast. Set projection.facility = ''plm_alm'', or the update of %s to ''fixed''.'], p, b.name, char(u), ...
                o.projection.facility, b.name);
        end
end
end


function tf = uses_mean(r)
% true if the rule has the term mean (hetlearn.plm.rule_terms)
tf = uses_term(r, 'mean');
end


function tf = uses_term(r, name)
if isstruct(r)
    r = r.expr;
end
tf = ~isempty(regexp(char(r), ['(?<!\w)' name '(?!\w)'], 'once'));
end


function check_type_plm(o, p, name, id)
% a type's own PLM: a shorthand, or fields of beliefs.plm. What the type then uses is checked as beliefs.plm
short = {'ar1', 'ar2', 'ar1_noconst', 'var1'};
if ischar(p)
    if ~any(strcmp(p, short))
        error(id, 'Option "%s" = ''%s'' is not one of: %s.', name, p, strjoin(short, ', '));
    end
    return
end
if ~(isstruct(p) && isscalar(p))
    error(id, 'Option "%s" must be one of: %s, or a struct with fields of beliefs.plm.', name, strjoin(short, ', '));
end
try
    merge(o.beliefs.plm, p, '.beliefs.plm');              % fields that beliefs.plm does not have
    validate_plm(hetlearn.agent_types('plm', o.beliefs.plm, p));
catch err
    error(id, 'Option "%s": %s', name, err.message);
end
end


function check_type_gain(o, g, name, id)
% a type's own gain options, merged over gain and checked as gain
if ~(isstruct(g) && isscalar(g))
    error(id, 'Option "%s" must be a struct with fields of gain, or [].', name);
end
try
    q = merge(o.gain, g, '.gain');
    q.rule = tochar(q.rule, 'gain.rule');
    q.koz.structure = tochar(q.koz.structure, 'gain.koz.structure');
    q.koz.error = tochar(q.koz.error, 'gain.koz.error');
    q.koz.master = tocell(q.koz.master, 'gain.koz.master');
    fn(q.rule, 'gain');
    num(q.value, @(x) x > 0 && x <= 1, 'gain.value', 'in (0, 1]');
    ot = o;
    ot.gain = hetlearn.agent_types('gain', o.gain, g);    % as the type uses it
    validate_gain(ot);
catch err
    error(id, 'Option "%s": %s', name, err.message);
end
end


function check_rule(r, name, id)
% 'rule' types: the expression, or struct('expr', ..., 'params', struct of numbers)
if isstruct(r) && isscalar(r)
    bad = setdiff(fieldnames(r), {'expr', 'params'});
    if ~isempty(bad)
        error(id, 'Unknown field(s) in option "%s": %s (fields: expr, params).', name, strjoin(bad', ', '));
    end
    if ~isfield(r, 'expr')
        error(id, 'Option "%s" needs the field expr.', name);
    end
    e = r.expr;
    if isfield(r, 'params') && ~isempty(r.params)
        pr = r.params;
        if ~(isstruct(pr) && isscalar(pr) && all(cellfun(@(f) isnumeric(pr.(f)) && isscalar(pr.(f)) ...
                && isreal(pr.(f)) && isfinite(pr.(f)), fieldnames(pr))))
            error(id, 'Option "%s.params" must be a struct of finite numbers.', name);
        end
    end
else
    e = r;
end
if isstring(e) && isscalar(e)
    e = char(e);
end
if ~(ischar(e) && ~isempty(strtrim(e)) && ~isempty(regexp(e, '^[\w\s\.\+\-\*/\(\)\{\},]+$', 'once')))
    error(id, ['Option "%s" must hold the rule expression (names, numbers, + - * / ( ) and lags x{-k}), ' ...
        'e.g. ''0'' or ''0.65*x{-1} + 0.35*self{-1}'', or struct(''expr'', ..., ''params'', ...).'], name);
end
end


% -------------------------------------------------------------------------
function validate_transforms(o)
% expectations.transforms; equation labels and
% variables are checked against the model by the generator
X = o.expectations.transforms;
if isempty(X)
    return
end
ID = 'hetlearn:options:transforms';
kinds = {'multiplier', 'diagnostic', 'myopia_anchoring'};
pop = population(o);
for i = 1:numel(X)
    x = X(i);
    p = sprintf('expectations.transforms(%d)', i);
    if ischar(x.kind) && any(strcmp(x.kind, {'partial_adjustment', 'wedge'}))
        error('hetlearn:options:removed', ['Option "%s.kind" = ''%s'' is not supported; ' ...
            'the kinds are ''multiplier'', ''diagnostic'' and ''myopia_anchoring''.'], p, x.kind);
    end
    if ~(ischar(x.kind) && any(strcmp(x.kind, kinds)))
        error(ID, 'Option "%s.kind" must be one of: %s.', p, strjoin(kinds, ', '));
    end
    p = sprintf('%s (''%s'')', p, x.kind);
    if iscell(x.types)
        if ~iscellstr(x.types) || ~all(ismember(x.types, [pop, {'RE'}]))
            error(ID, 'Option "%s.types" must be ''all'' or names of the population (%s).', p, ...
                strjoin(unique([pop, {'RE'}], 'stable'), ', '));
        end
    elseif ~strcmp(x.types, 'all')
        error(ID, 'Option "%s.types" must be ''all'' or a cellstr of type names.', p);
    end
    if iscell(x.scope)
        ok = iscellstr(x.scope) && all(cellfun(@(s) ~isempty(regexp(s, '^[A-Za-z]\w*(@.*\S.*)?$', 'once')), x.scope));
        if ~ok
            error(ID, ['Option "%s.scope" must be ''learning'', ''all'' or a cellstr of variables and ' ...
                '''x@<exact equation label>'' entries.'], p);
        end
    elseif ~any(strcmp(x.scope, {'learning', 'all'}))
        error(ID, 'Option "%s.scope" must be ''learning'', ''all'' or a cellstr.', p);
    end
    if ~isempty(x.exclude) && ~(iscellstr(x.exclude) && all(cellfun(@isvarname, x.exclude)))
        error(ID, 'Option "%s.exclude" must be a cellstr of variable names.', p);
    end
    v = x.value;
    isnum = @(v, n) isnumeric(v) && isreal(v) && numel(v) == n && all(isfinite(v(:)));
    switch x.kind
        case 'multiplier'
            ok = isnum(v, 1) && v >= 0;
            what = 'a number m >= 0 (1 = identity)';
        case 'diagnostic'
            ok = isnum(v, 1);
            what = 'a number (theta; 0 = identity)';
        otherwise    % myopia_anchoring
            ok = isnum(v, 2);
            what = '[omega_f, b] ([1 0] = identity)';
    end
    if ~ok
        error(ID, 'Option "%s.value" must be %s.', p, what);
    end
end
end


function pop = population(o)
% type names of the population: the listed types, or the default pair
T = o.expectations.types;
if isempty(T)
    pop = {'RE', 'BR'};
else
    pop = {T.name};
end
end


% -------------------------------------------------------------------------
function validate_by_type(o)
% shares.init, shares.fixed: structs by type name; every type forecasts
% every learning variable, so the shares of all types sum to 1
ID = 'hetlearn:options:value';
pop = population(o);
known = unique([pop, {'RE'}], 'stable');
for nm = {'init', 'fixed'}
    s = o.shares.(nm{1});
    p = ['shares.' nm{1}];
    if isempty(s)
        continue
    end
    if ~(isstruct(s) && isscalar(s))
        error(ID, 'Option "%s" must be a struct by type name, or [].', p);
    end
    f = fieldnames(s)';
    bad = setdiff(f, known);
    if ~isempty(bad)
        error(ID, 'Option "%s": %s not a type of the population (%s).', p, strjoin(bad, ', '), strjoin(known, ', '));
    end
    for j = 1:numel(f)
        num(s.(f{j}), @(x) x >= 0 && x <= 1, sprintf('%s.%s', p, f{j}), 'in [0, 1]');
    end
    miss = setdiff(pop, f);
    if ~isempty(miss)
        error(ID, 'Option "%s" gives no share for type(s) %s.', p, strjoin(miss, ', '));
    end
    groups = {f};
    gname = {'all learning variables'};
    for j = 1:numel(groups)
        tot = sum(cellfun(@(n) double(s.(n)), groups{j}));
        if abs(tot - 1) > 1e-10
            error(ID, 'Option "%s": the shares of %s (%s) sum to %.12g, not 1.', p, gname{j}, ...
                strjoin(groups{j}, ', '), tot);
        end
    end
end
end


function enum(val, allowed, name)
if ~any(strcmp(val, allowed))
    error('hetlearn:options:value', 'Option "%s" = ''%s'' is not one of: %s.', ...
        name, val, strjoin(allowed, ', '));
end
end


function num(val, test, name, what)
if ~(isnumeric(val) && isscalar(val) && isreal(val) && ~isnan(val) && test(double(val)))
    error('hetlearn:options:value', 'Option "%s" must be a numeric scalar %s.', name, what);
end
end


function fn(rule, pkg)
if isempty(which(['hetlearn.' pkg '.' rule]))
    error('hetlearn:options:value', ...
        'Option "%s.rule" = ''%s'': no function hetlearn.%s.%s found.', pkg, rule, pkg, rule);
end
end


function validate_social(s)
% beliefs.social.*; the names in by_var are checked by hetlearn.load_model
a = s.agents;
if ~(isnumeric(a) && isscalar(a) && isreal(a) && (a == Inf || (isfinite(a) && a >= 2 && a == 2*round(a/2))))
    error('hetlearn:options:value', ['Option "beliefs.social.agents" must be an even number of agents (they meet in pairs) ' ...
        'or Inf (very many agents).']);
end
num(s.probability, @(x) x > 0 && x <= 1, 'beliefs.social.probability', 'in (0, 1]');
num(s.size, @(x) x > 0 && isfinite(x), 'beliefs.social.size', '> 0');
if ~isstruct(s.by_var)
    error('hetlearn:options:type', 'Option "beliefs.social.by_var" must be a struct.');
end
v = struct2cell(s.by_var);
for i = 1:numel(v)
    num(v{i}, @(x) x > 0 && isfinite(x), 'beliefs.social.by_var.<x>', '> 0');
end
enum(s.unit, {'error', 'model'}, 'beliefs.social.unit');
num(s.memory, @(x) x >= 0 && x < 1, 'beliefs.social.memory', 'in [0, 1)');
enum(s.coefficients, {'all', 'constant'}, 'beliefs.social.coefficients');
num(s.seed, @(x) x >= 0 && x == round(x) && x < 2^32, 'beliefs.social.seed', 'a whole number of 0 or more');
end


function validate_gain(o)
% gain.koz.* (DESIGN 18); master names are checked against the PLM by hetlearn.gain.koz
k = o.gain.koz;
enum(k.structure, {'common', 'per_variable'}, 'gain.koz.structure');
enum(k.error, {'rls', 'forecast'}, 'gain.koz.error');
num(k.mu, @(x) x >= 0 && isfinite(x), 'gain.koz.mu', '>= 0 (0 = constant gain)');
num(k.error_scale, @(x) x > 0 && isfinite(x), 'gain.koz.error_scale', '> 0');
num(k.Rg0, @(x) isfinite(x), 'gain.koz.Rg0', '(finite)');
b = k.bounds;
if ~(isnumeric(b) && isreal(b) && numel(b) == 2 && all(isfinite(b(:))) && b(1) > 0 ...
        && b(1) <= b(2) && b(2) <= 1)
    error('hetlearn:options:value', ...
        'Option "gain.koz.bounds" must be [lower, upper] with 0 < lower <= upper <= 1.');
end
if ~isempty(k.gamma0)
    num(k.gamma0, @(x) x > 0 && x <= 1, 'gain.koz.gamma0', 'in (0, 1], or []');
end
if ~(isstruct(o.gain.decreasing) && isscalar(o.gain.decreasing))
    error('hetlearn:options:type', 'Option "gain.decreasing" is a group of options and must be a struct.');
end
num(o.gain.decreasing.t0, @(x) x >= 0 && isfinite(x), 'gain.decreasing.t0', '>= 0');
bad = k.master(~cellfun(@isvarname, k.master));
if ~isempty(bad)
    error('hetlearn:options:value', 'Option "gain.koz.master" must hold variable names; not valid: %s.', ...
        strjoin(bad, ', '));
end
if strcmp(o.gain.rule, 'koz')
    if isempty(k.gamma0)
        g0 = o.gain.value;
        src = 'gain.value';
        if strcmp(k.structure, 'per_variable')
            gv = cell2mat(struct2cell(o.gain.by_var));
            g0 = [g0; gv(:)];
            src = 'gain.value and gain.by_var';
        end
    else
        g0 = k.gamma0;
        src = 'gain.koz.gamma0';
    end
    if any(g0 < b(1) | g0 > b(2))
        error('hetlearn:options:value', ...
            'gain.rule = ''koz'': the initial gain (%s = %s) must lie inside gain.koz.bounds [%g, %g].', ...
            src, mat2str(g0(:)', 4), b(1), b(2));
    end
end
end


function validate_param_values(v)
if ~(isstruct(v) && isscalar(v))
    error('hetlearn:options:type', 'Option "param_values" must be a struct of numbers by parameter name.');
end
f = fieldnames(v);
for i = 1:numel(f)
    num(v.(f{i}), @isfinite, ['param_values.' f{i}], '(finite)');
end
end


function validate_estimation(e)
% estimation.*; the rows of the parameter table are checked by hetlearn.estimation.problem, which knows the model
if ~(iscell(e.params) && (isempty(e.params) || size(e.params, 2) >= 4 && size(e.params, 2) <= 7))
    error('hetlearn:options:type', ['Option "estimation.params" must be a cell array with one row per ' ...
        'parameter and the columns name, prior, p1, p2, lower, upper, start (the last three may be left out).']);
end
if ~isempty(e.sample)
    s = [];
    if ~(ischar(e.sample) || iscell(e.sample) || isstruct(e.sample))
        s = double(e.sample);             % IRIS dates
    end
    if ~(numel(s) == 2 && all(isfinite(s)) && s(1) < s(2))
        error('hetlearn:options:value', 'Option "estimation.sample" must be [first, last], two dates in order, or [].');
    end
end
whole = @(x) x == round(x);
num(e.presample, @(x) x >= 0 && whole(x), 'estimation.presample', 'a non-negative integer');
num(e.mode.starts, @(x) x >= 1 && whole(x), 'estimation.mode.starts', 'a positive integer');
num(e.mode.max_iter, @(x) x >= 1 && whole(x), 'estimation.mode.max_iter', 'a positive integer');
num(e.mode.tol, @(x) x > 0 && isfinite(x), 'estimation.mode.tol', '> 0');
num(e.mode.seed, @(x) x >= 0 && whole(x), 'estimation.mode.seed', 'a non-negative integer');
num(e.sampler.draws, @(x) x >= 0 && whole(x), 'estimation.sampler.draws', 'a non-negative integer');
num(e.sampler.chains, @(x) x >= 1 && whole(x), 'estimation.sampler.chains', 'a positive integer');
num(e.sampler.burn, @(x) x > 0 && x < 1, 'estimation.sampler.burn', 'in (0, 1)');
num(e.sampler.acceptance, @(x) x > 0 && x < 1, 'estimation.sampler.acceptance', 'in (0, 1)');
num(e.sampler.seed, @(x) x >= 0 && whole(x), 'estimation.sampler.seed', 'a non-negative integer');
end


function validate_policy(o)
% policy.* (DESIGN 13); target names are checked against spec.policy by
% hetlearn.policy.setup
p = o.policy;
enum(p.mode, {'rule', 'ramsey'}, 'policy.mode');
enum(p.type, {'commitment', 'discretion'}, 'policy.type');
if ~isstruct(p.loss) || ~isscalar(p.loss) || ~all(cellfun(@(f) isnumeric(p.loss.(f)) ...
        && isscalar(p.loss.(f)) && isfinite(p.loss.(f)) && p.loss.(f) >= 0, fieldnames(p.loss)))
    error('hetlearn:options:value', 'Option "policy.loss" must be a struct of non-negative weights by target name.');
end
if ~isempty(p.discount)
    num(p.discount, @(x) x > 0 && x <= 1, 'policy.discount', 'in (0, 1]');
end
if ~isempty(p.loss_horizon)
    num(p.loss_horizon, @(x) x >= 1 && x == round(x), 'policy.loss_horizon', 'a positive integer');
end
end


function validate_density(o)
% history.realtime and density.* (DESIGN 14, 17)
flag(o.history.realtime, 'history.realtime');
d = o.density;
flag(d.enabled, 'density.enabled');
flag(d.keep_draws, 'density.keep_draws');
flag(d.fast_path, 'density.fast_path');
enum(d.sigma, {'calibrated', 'smoothed'}, 'density.sigma');
enum(d.method, {'normal', 'bootstrap'}, 'density.method');
num(d.ndraws, @(x) x >= 1 && x == round(x), 'density.ndraws', 'a positive integer');
num(d.seed, @(x) x >= 0 && x == round(x), 'density.seed', 'a non-negative integer');
q = d.quantiles;
if ~(isnumeric(q) && isvector(q) && isreal(q) && all(q > 0 & q < 1))
    error('hetlearn:options:value', 'Option "density.quantiles" must be a vector of numbers in (0, 1).');
end
if logical(d.enabled) && isempty(d.shocks)
    error('hetlearn:options:missing', 'density.enabled = true needs density.shocks.');
end
end


function flag(val, name)
if ~(islogical(val) || isnumeric(val)) || ~isscalar(val)
    error('hetlearn:options:type', 'Option "%s" must be true or false.', name);
end
end
