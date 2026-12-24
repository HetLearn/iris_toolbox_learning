function R = test_inputs()
%TEST_INPUTS  Edited and mistaken inputs on the toy NK model: no old file, value or typo passes silently.
%
%   R = test_inputs()   returns a struct array of checks (name, pass, msg).
%
%   N1 dates and paths: a reversed date range, a shock outside the horizon, a condition with an unknown
%      field or without a finite value
%   N2 generated files: a changed rule constant, a changed included file, a model edited and restored, a
%      package with the same file names in the current folder
%   N3 model text: a nonlinear derived regressor, section keywords with hyphens, !log_variables
%   N4 options that nothing reads (hetlearn:options:noEffect), unknown fields of user beliefs, policy
%      targets with other names than the default loss
%   N5 gain options and user beliefs with an intercept-only ('re_mean') type
%   N6 comparison files of an earlier run of the same scenario
%   The packages are copies of tests/toy_nk in a temporary folder, removed at the end. About 1 minute.

R = struct('name', {}, 'pass', {}, 'msg', {});
here = fileparts(mfilename('fullpath'));
toyDir = fullfile(here, 'toy_nk');
if exist(fullfile(toyDir, 'data', 'nk3_database.csv'), 'file') ~= 2
    addpath(toyDir);
    build_toy_database();
end
tmp = tempname;
mkdir(tmp);
wdir = pwd;
done = onCleanup(@() clean(wdir, tmp));
pack = @(name) copy_package(toyDir, fullfile(tmp, name));
base = struct('id', 'toy_inputs');
base.forecast = struct('origin', qq(2020, 4), 'horizon', 8);
base.expectations = struct('mode', 'switching', 'variables', {{'y', 'pie'}});
base.switching.intensity = 0.25;
hz = qq(2021, 1):qq(2022, 4);
D = pack('main');
run = @(cfg) hetlearn.run(set_model(cfg, D), 'quiet', true, 'save', false);

% ---- N1: dates and paths ------------------------------------------------------------------
R = add(R, 'inputs N1: a date range in reverse order is an error', ...
    @() throws('hetlearn:util:dates', @() hetlearn.util.to_dates([qq(2021, 4), qq(2021, 1)])));
c = base;
c.shocks.add = {{'e_g', qq(2020, 3), 1}};
R = add(R, 'inputs N1: a shock dated before the horizon is an error', ...
    @() throws('hetlearn:engine:shocks', @() run(c)));
c = base;
c.conditions = struct('variable', 'r', 'shock', 'e_r', 'dates', hz(1:2), 'values', 0.25, 'typ', 'delta');
R = add(R, 'inputs N1: a misspelt field of conditions is an error', ...
    @() throws('hetlearn:options:unknown', @() run(c)));
c.conditions = struct('variable', 'r', 'shock', 'e_r', 'dates', hz(1:2), 'values', [0.25; NaN]);
R = add(R, 'inputs N1: a condition without a finite value is an error', ...
    @() throws('hetlearn:engine:conditions', @() run(c)));

% ---- N2: generated files --------------------------------------------------------------------
R = add(R, 'inputs N2: a changed rule constant reaches the model and the agents', @() rule_constant(D, base));
R = add(R, 'inputs N2: an edit in an included file rebuilds the extended model', @() included_file(pack('inc'), base));
R = add(R, 'inputs N2: a model edited and restored gives its own anchored coefficients again', ...
    @() edit_and_restore(pack('edit'), base));
R = add(R, 'inputs N2: parameters and data come from the package, not from the current folder', ...
    @() other_folder(pack('one'), pack('two'), base));

% ---- N3: model text -------------------------------------------------------------------------
c = base;
c.beliefs.plm.derived.z = 'y*pie';
c.beliefs.plm.by_var.pie = struct('regressors', {{'pie{-1}', 'z{-1}'}}, 'constant', true);
R = add(R, 'inputs N3: a nonlinear derived regressor is an error', ...
    @() throws('hetlearn:extend_model:derived', @() load_toy(D, c)));
R = add(R, 'inputs N3: section keywords with hyphens give the same model', @() hyphens(D, pack('hyphen'), base));
R = add(R, 'inputs N3: a model with !log_variables is refused by name', @() log_variables(pack('logs'), base));

% ---- N4: options that nothing reads -------------------------------------------------------------
id = 'hetlearn:options:noEffect';
R = add(R, 'inputs N4: the base options give no warning', @() quiet_load(id, @() load_toy(D, base)));
S = {'an empty learning set in a learning mode', 'expectations.variables', {}
    'beliefs.init.values without the method ''user''', 'beliefs.init.values', struct('pie', struct('alpha', 5))
    'shares.fixed_n2 in a switching run', 'shares.fixed_n2', 0.9
    'shares.fixed in a switching run', 'shares.fixed', struct('RE', 0.5, 'BR', 0.5)
    'shares.master with a share per variable', 'shares.master', 'pie'
    'shocks.exclude without a shock source', 'shocks.exclude', {'e_r'}};
for i = 1:size(S, 1)
    R = add(R, ['inputs N4: warning for ' S{i, 1}], ...
        @() warns(id, @() hetlearn.load_options(set_field(base, S{i, 2}, S{i, 3}))));
end
R = add(R, 'inputs N4: warning for a name in gain.by_var that does not learn', ...
    @() warns(id, @() load_toy(D, set_field(base, 'gain.by_var', struct('pi', 0.1)))));
W = {'the gain of a type that learns with the Kalman filter', struct('update', 'kf', 'gain', struct('value', 0.1))
    'the gain of a type with fixed beliefs', struct('update', 'fixed', 'gain', struct('rule', 'decreasing'))
    'the gain value of a type with a decreasing gain', struct('gain', struct('rule', 'decreasing', 'value', 0.1))
    'a name in the gain.by_var of a type that does not learn', struct('gain', struct('by_var', struct('pi', 0.1)))};
for i = 1:size(W, 1) + 1
    t = struct('name', 'BR', 'kind', 'plm');
    c = base;
    if i > size(W, 1)                              % own options that are read, and a start value for three types
        t.gain = struct('by_var', struct('pie', 0.1));
        c.expectations.types = {struct('name', 'RE', 'kind', 're'), t};
        c.shares.init_n2 = 0.4;
        R = add(R, 'inputs N4: no warning for the gain.by_var of a type and shares.init_n2 with the types RE and BR', ...
            @() quiet_load(id, @() load_toy(D, c)));
        c.expectations.types{end+1} = struct('name', 'TB', 'kind', 'rule', 'rule', '0');
        R = add(R, 'inputs N4: warning for shares.init_n2 with other types than RE and BR', ...
            @() warns(id, @() load_toy(D, c)));
        break
    end
    for q = fieldnames(W{i, 2})'
        t.(q{1}) = W{i, 2}.(q{1});
    end
    c.expectations.types = {struct('name', 'RE', 'kind', 're'), t};
    R = add(R, ['inputs N4: warning for ' W{i, 1}], @() warns(id, @() load_toy(D, c)));
end
c = base;
c.expectations.mode = 'fixed_shares';
c.shares.fixed_n2 = struct('y', 0.5, 'pie', 0.5, 'r', 0.5);
R = add(R, 'inputs N4: warning for a name in shares.fixed_n2 that does not learn', @() warns(id, @() load_toy(D, c)));
c = base;
c.beliefs.init = struct('method', 'user', 'values', struct('pie', struct('apha', 0.1)));
R = add(R, 'inputs N4: a misspelt field of beliefs.init.values is an error', ...
    @() throws('hetlearn:init:field', @() run(c)));
R = add(R, 'inputs N4: policy targets with other names than the default loss', @() other_targets(pack('policy'), base));

% ---- N5: the intercept-only type --------------------------------------------------------------
T = {struct('name', 'RE', 'kind', 're'), struct('name', 'BR', 'kind', 'plm'), struct('name', 'IO', 'kind', 're_mean')};
c = set_field(base, 'expectations.types', T);
R = add(R, 'inputs N5: gain.by_var.<x> holds for the intercept-only type too', @() mean_by_var(run, c));
R = add(R, 'inputs N5: a type''s own gain value goes before an inherited gain.by_var', @() own_value(run, c));
R = add(R, 'inputs N5: gain.koz.master names a learning variable for every type', @() mean_master(run, c));
c.beliefs.init = struct('method', 'user', 'values', struct('pie', struct('beta', 0.3)));
R = add(R, 'inputs N5: user beliefs of one type give no warning for another', ...
    @() quiet_load('hetlearn:init:unusedValues', @() run(c)));
c.beliefs.init.values.zz = struct('alpha', 0);
R = add(R, 'inputs N5: warning for user beliefs that no type has', ...
    @() warns('hetlearn:init:unusedValues', @() run(c)));

% ---- N6: comparison files ----------------------------------------------------------------------
R = add(R, 'inputs N6: comparison files of an earlier run are removed', @() old_comparison(D, base, tmp));
end


% =========================================================================
function [ok, msg] = rule_constant(D, base)
rho = [0.3, 0.7];
v = NaN(2, 2);
for i = 1:2
    c = set_field(base, 'expectations.types', {struct('name', 'RE', 'kind', 're'), struct('name', 'NV', ...
        'kind', 'rule', 'rule', struct('expr', 'rho*x{-1}', 'params', struct('rho', rho(i))))});
    [m, info] = load_toy(D, c);
    v(1, i) = m.rho__NV;
    v(2, i) = info.nt.types(2).rule.pie.param_values.rho;
end
ok = isequal(v, [rho; rho]);
msg = mat2str(v);
end


function [ok, msg] = included_file(D, base)
f = fullfile(D, 'nk3.model');
txt = fileread(f);
eqn = 'u = rho_u*u{-1} + e_u;';
put(f, strrep(txt, eqn, '!include(cost.inc)'));
put(fullfile(D, 'cost.inc'), eqn);
[~, i1] = load_toy(D, base);
t1 = fileread(i1.meta.ext_file);
put(fullfile(D, 'cost.inc'), strrep(eqn, 'rho_u', '0.9'));
[~, i2] = load_toy(D, base);
t2 = fileread(i2.meta.ext_file);
ok = contains(t1, eqn) && contains(t2, strrep(eqn, 'rho_u', '0.9')) && ~contains(t2, eqn);
msg = sprintf('hash %s -> %s', i1.meta.source_hash(1:8), i2.meta.source_hash(1:8));
end


function [ok, msg] = edit_and_restore(D, base)
% all extended files of a model share <name>_norm.model, the reference of the anchored coefficients
f = fullfile(D, 'nk3.model');
txt = fileread(f);
[~, i1] = load_toy(D, base);
put(f, strrep(txt, 'u = rho_u*u{-1}', 'u = 0.9*u{-1}'));
[~, i2] = load_toy(D, set_field(base, 'beliefs.plm.default', 'ar2'));
put(f, txt);
[~, i3] = load_toy(D, base);
ok = isequal(i1.anchor.c, i3.anchor.c) && ~isequal(i1.anchor.c, i2.anchor.c);
msg = sprintf('largest coefficient of pie: %.4g, edited %.4g, restored %.4g', max(abs(i1.anchor.c.pie)), ...
    max(abs(i2.anchor.c.pie)), max(abs(i3.anchor.c.pie)));
end


function [ok, msg] = other_folder(D1, D2, base)
f = fullfile(D2, 'nk3_params.m');
put(f, strrep(fileread(f), 'p.kap = 0.05;', 'p.kap = 0.10;'));
f = fullfile(D2, 'data', 'nk3_database.csv');
put(f, regexprep(fileread(f), '("2010Q1",)[^,]*', '$1-99.5'));
back = cd(D1);
done = onCleanup(@() cd(back)); %#ok<NASGU>
[~, info] = load_toy(D2, base);
d = hetlearn.load_database(hetlearn.load_spec(D2));
v = d.obs_y(qq(2010, 1));
ok = info.params.kap == 0.10 && v == -99.5;
msg = sprintf('kap %.2f, obs_y in 2010Q1 %.1f', info.params.kap, v);
end


function [ok, msg] = hyphens(D, H, base)
f = fullfile(H, 'nk3.model');
put(f, regexprep(fileread(f), '!(transition|measurement)_', '!$1-'));
m1 = load_toy(D, base);
m2 = load_toy(H, base);
a = srf(m1, 1:20);
b = srf(m2, 1:20);
x = cellstr(get(m1, 'xList'));
d = max(cellfun(@(n) max(max(abs(a.(n)(1:20, :) - b.(n)(1:20, :)))), x));
ok = isequal(x, cellstr(get(m2, 'xList'))) && d < 1e-12;
msg = sprintf('largest IRF difference %.2g', d);
end


function [ok, msg] = log_variables(D, base)
f = fullfile(D, 'nk3.model');
put(f, [fileread(f), newline, '!log_variables', newline, '    r', newline]);
[ok, msg] = throws('hetlearn:extend_model:logVariables', @() load_toy(D, base));
end


function [ok, msg] = other_targets(D, base)
id = 'hetlearn:options:noEffect';
spec = hetlearn.load_spec(D);
spec.policy.targets = struct('pinf', 'pie', 'gap', 'y');
[a, msg] = quiet_load(id, @() hetlearn.load_model(spec, base));
[~, info] = hetlearn.load_model(spec, base);
w = info.policy.weights;
spec.policy.targets = struct('infl', 'pie', 'gap', 'y');
[b, msg2] = warns(id, @() hetlearn.load_model(spec, base));
c = throws('hetlearn:policy:unknownTarget', @() hetlearn.load_model(spec, ...
    set_field(base, 'policy.loss', struct('pinf', 1))));
ok = a && b && c && w.pinf > 0 && w.gap == 0;
msg = strjoin({msg, msg2}, '; ');
end


function [ok, msg] = mean_by_var(run, c)
c.gain = struct('rule', 'constant', 'value', 0.05, 'by_var', struct('pie', 0.2));
r = run(c);
t = r.dates.record(5);
g = [r.learning.pie__BR.gain(t), r.learning.pie_feRE__IO.gain(t), r.learning.y__BR.gain(t), ...
    r.learning.y_feRE__IO.gain(t)];
ok = isequal(g, [0.2, 0.2, 0.05, 0.05]);
msg = mat2str(g);
end


function [ok, msg] = own_value(run, c)
c.gain = struct('rule', 'constant', 'value', 0.05, 'by_var', struct('pie', 0.2));
c.expectations.types{2}.gain = struct('value', 0.1);
r = run(c);
t = r.dates.record(5);
g = [r.learning.pie__BR.gain(t), r.learning.y__BR.gain(t), r.learning.pie_feRE__IO.gain(t), r.learning.y_feRE__IO.gain(t)];
ok = isequal(g, [0.1, 0.1, 0.2, 0.05]);
msg = mat2str(g);
end


function [ok, msg] = mean_master(run, c)
c.gain = struct('rule', 'koz', 'value', 0.05, 'koz', struct('mu', 0.01, 'master', 'pie'));
s = zeros(1, 2);
d = zeros(1, 2);
err = {'rls', 'forecast'};                         % the equation's residual, the type's forecast error
for i = 1:2
    c.gain.koz.error = err{i};
    c.gain.koz.master = 'pie';
    a = run(c);
    c.gain.koz.master = 'y';
    b = run(c);
    t = a.dates.record(6:end);
    g = a.learning.pie_feRE__IO.gain(t);
    s(i) = std(g);
    d(i) = max(abs(g - b.learning.pie_feRE__IO.gain(t)));
end
ok = all(s > 0) && all(d > 0);
msg = sprintf('gain of the intercept-only type: std %.2g, %.2g; changes with the master by up to %.2g, %.2g', s, d);
end


function [ok, msg] = old_comparison(D, base, tmp)
out = fullfile(tmp, 'results');
mkdir(fullfile(out, base.id));
old = fullfile(out, base.id, 'compare_earlier.csv');
put(old, 'x');
hetlearn.run(set_model(base, D), 'quiet', true, 'results_dir', out);
ok = exist(old, 'file') ~= 2 && exist(fullfile(out, base.id, 'paths.csv'), 'file') == 2;
msg = '';
end


% =========================================================================
function D = copy_package(src, D)
mkdir(D);
for f = {'model_spec.m', 'nk3.model', 'nk3_params.m'}
    copyfile(fullfile(src, f{1}), fullfile(D, f{1}));
end
copyfile(fullfile(src, 'data'), fullfile(D, 'data'));
end


function clean(wdir, tmp)
cd(wdir);
clear('model_spec', 'nk3_params');
rmdir(tmp, 's');
end


function put(f, txt)
fid = fopen(f, 'w');
fwrite(fid, txt);
fclose(fid);
end


function varargout = load_toy(D, cfg)
[varargout{1:max(1, nargout)}] = hetlearn.load_model(hetlearn.load_spec(D), cfg);
end


function c = set_model(c, D)
c.model = D;
end


function c = set_field(c, path, v)
p = strsplit(path, '.');
s = substruct('.', p{1});
for i = 2:numel(p)
    s = [s, substruct('.', p{i})]; %#ok<AGROW>
end
c = subsasgn(c, s, v);
end


function [ok, msg] = throws(id, f)
try
    f();
    ok = false;
    msg = 'no error';
catch err
    ok = strcmp(err.identifier, id);
    msg = err.message;
end
end


function [ok, msg] = warns(id, f)
[ok, msg] = gives(id, f);
if ~ok
    msg = ['no warning ' id];
end
end


function [ok, msg] = quiet_load(id, f)
[w, msg] = gives(id, f);
ok = ~w;
end


function [tf, msg] = gives(id, f)
% true if f gives the warning id; the warning is made an error, because IRIS resets lastwarn
ws = warning('error', id); %#ok<CTPCT>
back = onCleanup(@() warning(ws)); %#ok<NASGU>
tf = false;
msg = '';
try
    f();
catch err
    if ~strcmp(err.identifier, id)
        rethrow(err)
    end
    tf = true;
    msg = err.message;
end
end


function R = add(R, name, f)
try
    [ok, msg] = f();
catch err
    ok = false;
    msg = getReport(err, 'basic');
end
R(end + 1) = struct('name', name, 'pass', logical(ok), 'msg', msg);
end
