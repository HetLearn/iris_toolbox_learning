function R = test_br_regression()
%TEST_BR_REGRESSION  Regression gate of the bounded-rationality extensions.
%
%   R = test_br_regression()   returns a struct array of checks (name, pass, msg).
%
%   References: tests/reference/br_freeze.mat, frozen by tests/scenarios/make_br_freeze.m from the
%   code before the N-type extensions. Every later change reruns this suite. Numbers are compared to
%   1e-9 (relative above 1): a Kalman filter run on another machine, or without the original filter
%   cache, moves the paths by about 1e-11. The message of each check gives the largest difference.
%   About 2 minutes.
%
%   R1   the default and _relag generated files of SW07 and of the toy models nk3 and nk3l1, and
%        the normalized toy sources, have the frozen model code, line by line without comments
%        (br_generate writes them in a temporary copy of each package; the model caches are not
%        touched)
%   R2   the frozen runs, re-run from their stored partial option trees, equal the frozen results:
%        paths (every variable over the full range), learning records (every frozen series and
%        field), events, final learning state, dates, policy loss, history mode, and every frozen
%        merged option keeps its value. Options and output fields added after the freeze are listed
%        in the message, not failed (new options must default to off, so the runs cannot move).
%        Groups:
%        R2a tsw07_peak_re; R2b tsw07_switch_pinf, engine.step 'fast' (also equal to
%        tests/reference/tsw07_switch_pinf_fast.mat); R2c the same with 'iris' (also equal to
%        tsw07_switch_pinf_iris.mat); R2d the frozen baseline a1_re and a1_learn (test
%        copies tsw07_a1_re, tsw07_a1_learn), 'fast' and 'iris'; R2e-R2g the 2019Q4 IRF runs of
%        the further expectation rules: RE(t-1) and baseline without a shock and with +1 sd of
%        each SW07 shock in 2020Q1, and the baseline with -1 sd.
%   R3 (N-type syntax of the baseline) and R4 (transforms at their identity values) are in
%   test_ntypes and test_transforms.

R = struct('name', {}, 'pass', {}, 'msg', {});
here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, 'scenarios'));          % br_generate, model_code, ref_maxdiff, the tsw07_* copies
refFile = fullfile(here, 'reference', 'br_freeze.mat');
if exist(refFile, 'file') ~= 2
    R = add(R, 'br R0: reference tests/reference/br_freeze.mat exists', false, ...
        'missing: run tests/scenarios/make_br_freeze.m on the code to freeze');
    return
end
L = load(refFile, 'ref');
ref = L.ref;

% ---- R1: generated files ------------------------------------------------------------------
try
    G = br_generate();
    for i = 1:numel(ref.gen)
        g0 = ref.gen(i);
        nm = sprintf('br R1: %s %s generated file %s has the frozen model code', g0.package, ...
            g0.re_info, g0.file);
        k = find(strcmp({G.package}, g0.package) & strcmp({G.re_info}, g0.re_info) & strcmp({G.file}, g0.file));
        if numel(k) ~= 1
            R = add(R, nm, false, 'file not generated');
            continue
        end
        a = model_code(G(k).bytes);
        b = model_code(g0.bytes);
        ok = isequal(a, b);
        msg = sprintf('%d lines of code', numel(a));
        if ~ok
            j = find(~strcmp(a(1:min(end, numel(b))), b(1:min(end, numel(a)))), 1);
            if isempty(j)
                msg = sprintf('%s, frozen %d', msg, numel(b));
            else
                msg = sprintf('%s; first difference: "%s", frozen "%s"', msg, a{j}, b{j});
            end
        end
        R = add(R, nm, ok, msg);
    end
    new = setdiff(strcat({G.package}, '/', {G.re_info}, '/', {G.file}), ...
        strcat({ref.gen.package}, '/', {ref.gen.re_info}, '/', {ref.gen.file}));
    if ~isempty(new)
        R = add(R, 'br R1: no generated file beyond the frozen set', false, strjoin(new, ', '));
    end
catch err
    R = add(R, 'br R1: generated files have the frozen model code', false, err.message);
end

% ---- R2: runs ---------------------------------------------------------------------------------
groups = {
    'br R2a: tsw07_peak_re (fast) equals the freeze', {'tsw07'}, {'tsw07_peak_re'}, 'fast', ''
    'br R2b: tsw07_switch_pinf (fast) equals the freeze and tsw07_switch_pinf_fast.mat', ...
        {'tsw07'}, {'tsw07_switch_pinf'}, 'fast', 'tsw07_switch_pinf_fast.mat'
    'br R2c: tsw07_switch_pinf (iris) equals the freeze and tsw07_switch_pinf_iris.mat', ...
        {'tsw07'}, {'tsw07_switch_pinf'}, 'iris', 'tsw07_switch_pinf_iris.mat'
    'br R2d: frozen baseline a1_re, a1_learn (fast and iris) equal the freeze', ...
        {'baseline'}, {}, '', ''
    'br R2e: 2019Q4 IRF runs, RE(t-1), no shock and +1 sd of 7 shocks, equal the freeze', ...
        {'girf_re'}, {}, '', ''
    'br R2f: 2019Q4 IRF runs, baseline, no shock and +1 sd of 7 shocks, equal the freeze', ...
        {'girf_learn'}, {}, '', ''
    'br R2g: 2019Q4 IRF runs, baseline, -1 sd of 7 shocks, equal the freeze', ...
        {'girf_learn_minus'}, {}, '', ''};
newOpts = {};
for g = 1:size(groups, 1)
    sel = ismember({ref.runs.group}, groups{g, 2});
    if ~isempty(groups{g, 3})
        sel = sel & ismember({ref.runs.id}, groups{g, 3});
    end
    if ~isempty(groups{g, 4})
        sel = sel & strcmp({ref.runs.step}, groups{g, 4});
    end
    idx = find(sel);
    try
        okAll = ~isempty(idx);
        dMax = 0;
        notes = {};
        for k = idx
            r0 = ref.runs(k);
            res = hetlearn.run(r0.cfg, 'save', false, 'quiet', true);
            [bad, extra, d] = compare_run(res, r0);
            dMax = max(dMax, d);
            newOpts = union(newOpts, extra.cfg);
            if ~isempty(bad)
                okAll = false;
                notes{end+1} = sprintf('%s (%s): %d differences, e.g. %s', r0.id, r0.step, numel(bad), ...
                    strjoin(bad(1:min(4, end)), '; ')); %#ok<AGROW>
            end
            if ~isempty(extra.out)
                notes{end+1} = sprintf('%s: outputs added since the freeze: %s', r0.id, strjoin(extra.out, ', ')); %#ok<AGROW>
            end
            if ~isempty(groups{g, 5})
                E = load(fullfile(here, 'reference', groups{g, 5}), 'ref');
                [d, worst] = ref_maxdiff(res, E.ref);
                okAll = okAll && d <= 1e-9;
                notes{end+1} = sprintf('%s: max diff %.3g %s', groups{g, 5}, d, worst); %#ok<AGROW>
            end
        end
        msg = sprintf('%d runs (%s)', numel(idx), strjoin(unique({ref.runs(idx).id}, 'stable'), ', '));
        if okAll
            msg = sprintf('%s: max diff %.3g', msg, dMax);
        end
        if ~isempty(notes)
            msg = [msg, '; ', strjoin(notes, ' | ')]; %#ok<AGROW>
        end
        R = add(R, groups{g, 1}, okAll, msg);
    catch err
        R = add(R, groups{g, 1}, false, where(err));
    end
end
if ~isempty(newOpts)
    fprintf('test_br_regression: options added since the freeze (%s): %s\n', ref.made, strjoin(newOpts, ', '));
end
end


% =========================================================================================
function [bad, extra, d] = compare_run(res, r0)
% Compares a fresh run with a frozen one. bad: differences (cellstr); extra.cfg: options of res.cfg
% the freeze does not have; extra.out: other output fields it does not have; d: the largest
% difference within the tolerance. File hashes are left out: they move with comments and line endings.
bad = {};
ex = {};
d = 0;
pn = fieldnames(r0.paths);
rn = fieldnames(res.paths);
miss = setdiff(pn, rn);
plus = setdiff(rn, pn);
if ~isempty(miss)
    bad{end+1} = ['paths missing: ' strjoin(miss', ', ')];
end
if ~isempty(plus)
    bad{end+1} = ['paths added: ' strjoin(plus', ', ')];
end
both = intersect(pn, rn);
for j = 1:numel(both)
    [bad, ex, d] = cmp(res.paths.(both{j}), r0.paths.(both{j}), ['paths.' both{j}], bad, ex, d);
end
top = {'learning', 'events', 'state', 'dates', 'loss', 'history_mode'};
for j = 1:numel(top)
    [bad, ex, d] = cmp(res.(top{j}), r0.(top{j}), top{j}, bad, ex, d);
end
mf = setdiff(fieldnames(r0.meta), {'model_hash', 'refilter_hash'});
for j = 1:numel(mf)
    [bad, ex, d] = cmp(res.meta.(mf{j}), r0.meta.(mf{j}), ['meta.' mf{j}], bad, ex, d);
end
[bad, exCfg, d] = cmp(res.cfg, r0.opts, 'cfg', bad, {}, d);
extra = struct('cfg', {exCfg}, 'out', {ex});
end


function [bad, extra, d] = cmp(a, b, p, bad, extra, d)
% Recursive comparison of a (fresh) with b (frozen): numbers to the tolerance of near, the rest
% exactly. Fields b lacks are listed in extra; d is the largest numeric difference so far.
if isa(b, 'Series')
    if ~isa(a, 'Series') || ~isequaln(double(a.Start), double(b.Start))
        bad{end+1} = [p ' is not a Series on the same dates'];
        return
    end
    [ok, e] = near(a.Data, b.Data);
    [bad, d] = note(ok, e, p, bad, d);
elseif istable(b)
    if ~istable(a) || height(a) ~= height(b)
        bad{end+1} = sprintf('%s: %d rows, frozen %d', p, height_of(a), height(b));
        return
    end
    vb = b.Properties.VariableNames;
    va = a.Properties.VariableNames;
    for j = 1:numel(vb)
        q = sprintf('%s.%s', p, vb{j});
        if ~ismember(vb{j}, va)
            bad{end+1} = [q ' missing']; %#ok<AGROW>
        elseif isnumeric(b.(vb{j})) && isnumeric(a.(vb{j}))
            [ok, e] = near(a.(vb{j}), b.(vb{j}));
            [bad, d] = note(ok, e, q, bad, d);
        elseif ~isequaln(a.(vb{j}), b.(vb{j}))
            bad{end+1} = q; %#ok<AGROW>
        end
    end
    plus = setdiff(va, vb);
    for j = 1:numel(plus)
        extra{end+1} = [p '.' plus{j}]; %#ok<AGROW>
    end
elseif isstruct(b)
    if ~isstruct(a) || ~isequal(size(a), size(b))
        bad{end+1} = sprintf('%s: struct of size %s, frozen %s', p, mat2str(size(a)), mat2str(size(b)));
        return
    end
    fb = fieldnames(b);
    fa = fieldnames(a);
    miss = setdiff(fb, fa);
    for j = 1:numel(miss)
        bad{end+1} = [p '.' miss{j} ' missing']; %#ok<AGROW>
    end
    plus = setdiff(fa, fb);
    for j = 1:numel(plus)
        extra{end+1} = [p '.' plus{j}]; %#ok<AGROW>
    end
    both = intersect(fb, fa);
    for k = 1:numel(b)
        q = p;
        if numel(b) > 1
            q = sprintf('%s(%d)', p, k);
        end
        for j = 1:numel(both)
            [bad, extra, d] = cmp(a(k).(both{j}), b(k).(both{j}), [q '.' both{j}], bad, extra, d);
        end
    end
elseif iscell(b)
    if ~iscell(a) || ~isequal(size(a), size(b))
        bad{end+1} = sprintf('%s: cell of size %s, frozen %s', p, mat2str(size(a)), mat2str(size(b)));
        return
    end
    for k = 1:numel(b)
        [bad, extra, d] = cmp(a{k}, b{k}, sprintf('%s{%d}', p, k), bad, extra, d);
    end
elseif isnumeric(b) || islogical(b)
    if ~(isnumeric(a) || islogical(a)) || ~isequal(size(a), size(b))
        bad{end+1} = sprintf('%s: size %s, frozen %s', p, mat2str(size(a)), mat2str(size(b)));
        return
    end
    [ok, e] = near(a, b);
    [bad, d] = note(ok, e, p, bad, d);
elseif ischar(b) || isstring(b) || isa(b, 'function_handle')
    if ~isequal(class(a), class(b)) || ~isequal(a, b)
        bad{end+1} = p;
    end
else
    % IRIS dates (Dater) and other value objects
    try
        same = isequal(class(a), class(b)) && isequal(size(a), size(b)) && isequaln(double(a), double(b));
    catch
        same = isequaln(a, b);
    end
    if ~same
        bad{end+1} = p;
    end
end
end


function [ok, e] = near(a, b)
% a = b up to 1e-9, relative above 1, with the same size and the same missing values; e: the
% largest difference (Inf where the shapes or the missing values differ).
a = double(a);
b = double(b);
e = Inf;
if isequal(size(a), size(b)) && isequal(isnan(a), isnan(b))
    v = abs(a(:) - b(:)) ./ max(1, abs(b(:)));
    v(isnan(b(:)) | a(:) == b(:)) = 0;       % equal infinities differ by NaN
    e = max([0; v]);
end
ok = e <= 1e-9;
end


function [bad, d] = note(ok, e, p, bad, d)
if ok
    d = max(d, e);
else
    bad{end+1} = sprintf('%s (max diff %.3g)', p, e);
end
end


function h = height_of(a)
h = NaN;
if istable(a)
    h = height(a);
end
end


function s = where(err)
s = err.message;
if ~isempty(err.stack)
    s = sprintf('%s (%s, line %d)', s, err.stack(1).name, err.stack(1).line);
end
end


function R = add(R, name, pass, msg)
R(end+1) = struct('name', name, 'pass', logical(pass), 'msg', msg);
end
