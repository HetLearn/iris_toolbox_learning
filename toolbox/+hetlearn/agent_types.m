function A = agent_types(opts, varargin)
%AGENT_TYPES  Agent types of a run: expectations.types resolved against the other options (docs/USER_GUIDE.md sections 7.1-7.2).
%
%   A = hetlearn.agent_types(opts)
%   p = hetlearn.agent_types('plm', beliefs.plm, own)     % the PLM of a type with the field plm = own
%   g = hetlearn.agent_types('gain', gain, own)           % the gain options of a type with the field gain = own
%
%   Input
%     opts  merged options (hetlearn.load_options)
%
%   What a type sets itself goes before everything it inherits: a default of its own PLM also before
%   an inherited by_var and var, a gain value of its own also before an inherited by_var and koz.gamma0.
%
%   Output A (struct)
%     .ntype         true when expectations.types or expectations.transforms is
%                    set: the model comes from the N-type writer of
%                    hetlearn.extend_model (generator version 6; 7 with
%                    transforms, 8 with an 're_mean' type;
%                    9 with a 'level' type;
%                    <name>_ext_n<hash>.model). Transforms without types spell
%                    out the default pair RE ('re') and BR ('plm').
%     .engine        true when the engine takes its N-type path: N types, or the
%                    default pair RE/BR with shares.init, shares.fixed,
%                    switching.inertia, switching.performance = 'score' or
%                    switching.rule = 'bayes'. False: the two-type code
%                    (hetlearn.switching.discrete_choice), unchanged.
%     .legacy_file   true for the default pair on the N-type engine path: the
%                    model is the two-type file (x_exp1_RE, x_exp1_BR, n1_x,
%                    n2_x, alpha_x, beta_x)
%     .types(i)      one struct per type, the RE type first, then the others in
%                    the order given:
%                      name, kind ('re' | 'plm' | 'rule' | 're_mean' | 'level')
%                      variant   '' (the re_anchored switch of the generated file)
%                      variant_resolved  expectations.re_variant ('re', 're_mean')
%                      info      're', 're_mean', 'level', 'rule': resolved ('lagged'
%                                | 'current': expectations.re_info, or
%                                beliefs.info for rule types); 'plm': '' (the
%                                br_info_current switch)
%                      info_resolved
%                      plm       'plm': beliefs.plm, or the type's own: a shorthand
%                                replaces it, a struct is merged over it (see above); otherwise []
%                      rule      'rule': struct('expr', ..., 'params', struct)
%                      variables {} (every type forecasts every learning variable)
%                      update    beliefs.update or the type's own ('plm', 'rule',
%                                're_mean'); 'rule' and 're_mean' types learn a mean at
%                                most, for which an inherited 'sac' is 'rls'
%                      gain      the gain subtree, the type's own fields merged over it
%                                ('plm', 'rule', 're_mean')
%                      base, k   'level': the name of the type that is level 0, and the
%                                level; otherwise '' and 0
%                      inpop     true for a listed type; false for the RE type
%                                when it is not listed (always generated, share 0)
%     .names         {types.name}; .re index of the RE type (1)
%     .default_pair  true when the population is exactly RE (kind 're') and
%                    BR (kind 'plm'): shares.init = [] then means shares.init_n2
%     .gen           the generator's view (hetlearn.extend_model option 'types'):
%                    name, kind, variant, info, plm, rule, variables, base, k
%
%   Every type inherits its information set. A second 're' type is not
%   supported.
%   Kind 're_mean' (the intercept-only type): the RE type's forecast plus a learned mean
%   of its own error, with the RE type's variant and information. Kind 'level' (level-k
%   thinking): the forecast, with the information of the RE type, that is right in the
%   economy in which every agent forecasts like level k - 1; level 0 is the type
%   base (hetlearn.engine.levels). The N-type path takes switching.rule =
%   'discrete_choice' and 'bayes' only (error hetlearn:types:unsupported).
%
%   See also hetlearn.load_model, hetlearn.extend_model, hetlearn.engine.ntypes.

if ischar(opts)
    switch opts
        case 'plm'
            A = type_plm(varargin{:});
        case 'gain'
            A = type_gain(varargin{:});
        otherwise
            error('hetlearn:types:call', 'Unknown call hetlearn.agent_types(''%s'', ...).', opts);
    end
    return
end
T = opts.expectations.types;
sw = opts.switching;
A = struct();
hasTF = isfield(opts.expectations, 'transforms') && ~isempty(opts.expectations.transforms);
if isempty(T) && hasTF
    % forecast transforms are written by the N-type writer: without
    % expectations.types the population is the default pair, spelled out (RE kind 're', BR kind 'plm')
    T = default_pair_types();
end
A.ntype = ~isempty(T);
A.engine = A.ntype || ~isempty(opts.shares.init) || ~isempty(opts.shares.fixed) || strcmp(sw.rule, 'bayes') ...
    || sw.inertia ~= 0 || ~strcmp(sw.performance, 'squared_error');
A.legacy_file = ~A.ntype && A.engine;
if A.engine && ~any(strcmp(sw.rule, {'discrete_choice', 'bayes'}))
    error('hetlearn:types:unsupported', ['switching.rule = ''%s'': with N agent types (or shares.init, shares.fixed, ' ...
        'switching.inertia, switching.performance) only ''discrete_choice'' and ''bayes'' are available (their ' ...
        'N-type forms hetlearn.switching.discrete_choice_n and hetlearn.switching.bayes).'], sw.rule);
end

base = struct('name', '', 'kind', '', 'variant', '', 'variant_resolved', '', 'info', '', ...
    'info_resolved', '', 'plm', [], 'rule', [], 'variables', {{}}, 'update', '', 'gain', [], 'base', '', 'k', 0, ...
    'inpop', true);
types = base([]);
if ~A.ntype
    if A.engine
        types(1) = re_type(base, 'RE', opts, true);
        types(2) = plm_type(base, 'BR', opts);
    end
else
    names = {T.name};
    iRE = find(strcmp(names, 'RE'), 1);
    types(1) = re_type(base, 'RE', opts, ~isempty(iRE));
    for i = 1:numel(T)
        if i == iRE
            continue
        end
        t = T(i);
        switch t.kind
            case 'plm'
                b = plm_type(base, t.name, opts);
                b.plm = type_plm(b.plm, t.plm);
                b.update = pick(t.update, b.update);
                b.gain = type_gain(b.gain, t.gain);
            case 'rule'
                b = base;
                b.name = t.name;
                b.kind = 'rule';
                r = t.rule;
                if ~isstruct(r)
                    r = struct('expr', char(r), 'params', struct());
                elseif ~isfield(r, 'params') || isempty(r.params)
                    r.params = struct();
                end
                b.rule = struct('expr', char(r.expr), 'params', r.params);
                b.info = char(opts.beliefs.info);
                b.info_resolved = b.info;
                b.update = pick(t.update, of_a_mean(opts.beliefs.update));
                b.gain = type_gain(opts.gain, t.gain);
            case 're_mean'
                % the RE type's forecast plus a learned mean of its error (the intercept-only type)
                b = base;
                b.name = t.name;
                b.kind = 're_mean';
                b.variant_resolved = opts.expectations.re_variant;
                b.info = opts.expectations.re_info;
                b.info_resolved = b.info;
                b.update = pick(t.update, of_a_mean(opts.beliefs.update));
                b.gain = type_gain(opts.gain, t.gain);
            case 'level'
                b = base;
                b.name = t.name;
                b.kind = 'level';
                b.info = char(opts.expectations.re_info);
                b.info_resolved = b.info;
                b.update = 'fixed';
                b.gain = opts.gain;
                b.base = char(t.base);
                b.k = double(t.k);
            otherwise
                error('hetlearn:types:unsupported', 'expectations.types: kind ''%s'' (type %s) is not known.', ...
                    t.kind, t.name);
        end
        types(end+1) = b; %#ok<AGROW>
    end
end
A.types = types;
A.names = {types.name};
A.re = 1;
pop = types([types.inpop]);
A.default_pair = numel(pop) == 2 && all(ismember({'RE', 'BR'}, {pop.name})) ...
    && strcmp(pop(strcmp({pop.name}, 'RE')).kind, 're') && strcmp(pop(strcmp({pop.name}, 'BR')).kind, 'plm');
gen = struct('name', {}, 'kind', {}, 'variant', {}, 'info', {}, 'plm', {}, 'rule', {}, 'variables', {}, 'base', {}, 'k', {});
for i = 1:numel(types)
    b = types(i);
    gen(i) = struct('name', b.name, 'kind', b.kind, 'variant', b.variant, 'info', b.info, ...
        'plm', b.plm, 'rule', b.rule, 'variables', {b.variables}, 'base', b.base, 'k', b.k);
end
A.gen = gen;
end


% -------------------------------------------------------------------------
function T = default_pair_types()
% RE (kind 're') and BR (kind 'plm'), as hetlearn.load_options normalises a listed type (the same
% struct array as expectations.types spelled out)
T = struct('name', {'RE', 'BR'}, 'kind', {'re', 'plm'}, 'rule', {[], []}, 'plm', {[], []}, ...
    'update', {[], []}, 'gain', {[], []}, 'base', {[], []}, 'k', {[], []});
end


function b = re_type(b, name, opts, inpop)
% the RE type: it is the RE limit of every variant, so it follows expectations.re_variant and
% .re_info, which the RE filter (hetlearn.re_filter) and the history databank
% (hetlearn.engine.history_db) read; its variant stays the re_anchored switch of the generated file
b.name = name;
b.kind = 're';
b.variant = '';
b.variant_resolved = opts.expectations.re_variant;
b.info = char(opts.expectations.re_info);
b.info_resolved = b.info;
b.inpop = inpop;
end


function b = plm_type(b, name, opts)
% a learned PLM with the global beliefs.plm, beliefs.info (the br_info_current switch), update and gain
b.name = name;
b.kind = 'plm';
b.plm = opts.beliefs.plm;
b.info = '';
b.info_resolved = opts.beliefs.info;
b.update = opts.beliefs.update;
b.gain = opts.gain;
end


function v = pick(own, inherited)
if isempty(own)
    v = char(inherited);
else
    v = char(own);
end
end


function u = of_a_mean(u)
% beliefs.update for a type that learns a mean only: the mean of sample autocorrelation learning follows
% the recursion of least squares on a constant
u = char(u);
if strcmp(u, 'sac')
    u = 'rls';
end
end


function p = type_plm(p, own)
% beliefs.plm with the type's own PLM: a shorthand replaces it, a struct is merged over it. A default of the
% type's own holds for all its variables: inherited entries for single variables or for a VAR would undo it
if isempty(own)
    return
end
none = struct('variables', {{}}, 'lags', 1, 'constant', true);
if ischar(own)
    p = struct('default', own, 'by_var', struct(), 'derived', struct(), 'var', none);
    return
end
if isfield(own, 'default')
    p.by_var = struct();
    p.var = none;
end
p = merge(p, own);
end


function g = type_gain(g, own)
% gain with the type's own fields. A value of the type's own holds for all its variables and starts its endogenous
% gain: an inherited by_var or gamma0 would undo it
if isempty(own)
    return
end
if isfield(own, 'value')
    g.by_var = struct();
    g.koz.gamma0 = [];
end
g = merge(g, own);
g.rule = char(g.rule);
g.koz.structure = char(g.koz.structure);
g.koz.error = char(g.koz.error);
m = g.koz.master;
if isempty(m)
    g.koz.master = {};
else
    g.koz.master = reshape(cellstr(m), 1, []);
end
end


function a = merge(a, b)
% struct b over struct a, field by field
f = fieldnames(b);
for i = 1:numel(f)
    v = b.(f{i});
    if isfield(a, f{i}) && isstruct(v) && isscalar(v) && isstruct(a.(f{i})) && isscalar(a.(f{i}))
        a.(f{i}) = merge(a.(f{i}), v);
    else
        a.(f{i}) = v;
    end
end
end
