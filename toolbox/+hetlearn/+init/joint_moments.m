function M = joint_moments(src, sys, range)
%JOINT_MOMENTS  Second moments of the regressors and targets of all PLM equations together.
%
%   M = hetlearn.init.joint_moments(m, sys)           % unconditional moments of the solved model m
%   M = hetlearn.init.joint_moments(db, sys, range)   % sample moments of a databank over the dates range
%
%   Inputs
%     m, db   solved IRIS model, or struct of IRIS Series with every variable of the system
%     sys     closed PLM system (hetlearn.plm.build_system)
%     range   dates of the targets (regressors are taken at t - lag); [first, last] or all dates
%
%   Output M (struct); z_i holds the regressors of equation i, [1; regressors] with a constant
%     .zz   E[z_i z_j'], all equations stacked
%     .zy   E[z_i y_j], one column per target
%     .yy   E[y_i y_j]
%     .ix   cell: rows of equation i in the stacked vector
%
%   hetlearn.init.re_moments and hetlearn.init.training_ols give the moments of one equation at a time; the
%   Kalman filter of hetlearn.rls.kf works on all equations of a type together and needs the cross moments.
%
%   See also hetlearn.rls.kf, hetlearn.init.re_moments, hetlearn.init.training_ols.

nE = numel(sys.eq);
[nm, lg, ix] = elements(sys);              % the vector [z_1; ...; z_nE; y_1; ...; y_nE]: names and lags
isC = cellfun(@isempty, nm);
if isa(src, 'Model')
    G = from_model(src, sys, nm, lg, isC);
else
    G = from_data(src, nm, lg, isC, range);
end
nz = numel(nm) - nE;
M = struct('zz', G(1:nz, 1:nz), 'zy', G(1:nz, nz+1:end), 'yy', G(nz+1:end, nz+1:end), 'ix', {ix});
end


function [nm, lg, ix] = elements(sys)
% '' = the constant
nm = {};
lg = [];
ix = cell(1, numel(sys.eq));
for i = 1:numel(sys.eq)
    e = sys.eq(i);
    r = reshape(e.reg_names, 1, []);
    l = reshape(e.reg_lags, 1, []);
    if e.constant
        r = [{''}, r]; %#ok<AGROW>
        l = [0, l]; %#ok<AGROW>
    end
    ix{i} = numel(nm) + (1:numel(r));
    nm = [nm, r]; %#ok<AGROW>
    lg = [lg, l]; %#ok<AGROW>
end
nm = [nm, reshape({sys.eq.target}, 1, [])];
lg = [lg, zeros(1, numel(sys.eq))];
end


function G = from_model(m, sys, nm, lg, isC)
C = acf(m, 'order', max(sys.maxlag, 1));
names = cellstr(C.RowNames);
Cd = double(C);
Cd = Cd(:, :, :, 1);
n = numel(nm);
row = zeros(1, n);
for i = find(~isC)
    row(i) = find(strcmp(names, nm{i}), 1);
end
mu = levels(m, nm, isC);
if any(isnan(mu)) && isLinear(m)           % not computed yet (as in hetlearn.init.re_moments)
    mu = levels(sstate(m), nm, isC);
end
if any(isnan(mu))
    error('hetlearn:init:noSstate', 'Steady state of %s is NaN.', strjoin(unique(nm(isnan(mu))), ', '));
end
G = mu*mu';
for i = find(~isC)
    for j = find(~isC)
        d = lg(j) - lg(i);
        if d >= 0
            G(i, j) = G(i, j) + Cd(row(i), row(j), d + 1);
        else
            G(i, j) = G(i, j) + Cd(row(j), row(i), 1 - d);
        end
    end
end
end


function mu = levels(m, nm, isC)
% steady-state levels; 1 for the constant
ss = access(m, 'steady-level');
mu = ones(numel(nm), 1);
for i = find(~isC)
    mu(i) = real(ss.(nm{i}));
end
end


function G = from_data(db, nm, lg, isC, range)
range = range(:)';
if numel(range) == 2
    range = range(1):range(2);
end
Q = ones(numel(range), numel(nm));
for i = find(~isC)
    if ~isfield(db, nm{i})
        error('hetlearn:init:noData', 'Databank has no series %s.', nm{i});
    end
    v = double(db.(nm{i})(range - lg(i)));
    Q(:, i) = v(:, 1);
end
Q = Q(all(isfinite(Q), 2), :);
if size(Q, 1) < 2*numel(nm)
    error('hetlearn:init:shortSample', ['The training sample has %d quarters with data for every learned variable; ' ...
        'the joint moments of %d regressors and targets need at least %d.'], size(Q, 1), numel(nm), 2*numel(nm));
end
G = Q'*Q/size(Q, 1);
end
