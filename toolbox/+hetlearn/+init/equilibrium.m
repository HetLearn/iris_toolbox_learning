function [phi, R, info] = equilibrium(ctx, S, m)
%EQUILIBRIUM  Initial beliefs that reproduce themselves: a behavioral learning equilibrium.
%
%   [phi, R, info] = hetlearn.init.equilibrium(ctx, S, m)
%
%   Inputs
%     ctx   engine context with the share groups (hetlearn.engine.state_init)
%     S     initial state: the initial shares, and in .phi the beliefs from which the
%           iteration starts (the RE moments)
%     m     loaded model (hetlearn.load_model)
%   Outputs
%     phi   struct by PLM equation: the beliefs of the equilibrium
%     R     struct by PLM equation: E[z z'] of the regressors in the equilibrium
%     info  struct: .iterations, .distance (largest change of a coefficient in
%           the last evaluation of the map, relative to 1 + its size), .n_solve
%
%   When beliefs phi and the initial shares never change, the model has a law of
%   motion with constant coefficients. Agents who ran the regressions of their PLM
%   on data of that economy would find T(phi), the projection coefficients at its
%   unconditional moments (hetlearn.init.re_moments). The equilibrium is phi = T(phi):
%   the PLM may leave out variables that matter, but its coefficients agree with the
%   data that it creates (Hommes and Zhu 2014, Journal of Economic Theory 150). For
%   a PLM with the form of the RE solution it is the RE solution.
%
%   Method. The iteration starts at the RE moments and moves phi toward T(phi), as
%   learning would; the step becomes shorter when the direction turns around and longer
%   when it does not. Close to the equilibrium the last iterates are combined
%   (Anderson acceleration). With several equilibria the result is the one that this
%   path leads to. An error (hetlearn:init:equilibrium) says that there is none: the path
%   leads to beliefs for which the model has no unique stable solution, or does not settle.
%
%   See also hetlearn.init.re_moments, hetlearn.engine.state_init.

tg = {ctx.sys.eq.target};
n = cellfun(@(t) numel(S.phi.(t)), tg);
n1m = hetlearn.engine.shares_for_mode(ctx, S);
ws = warning('off', 'all');                % trial solves outside the stable region
back = onCleanup(@() warning(ws));
C = struct('ctx', ctx, 'm', m, 'n1m', n1m, 'tg', {tg}, 'n', n, 'n_solve', 0);

x0 = pack(S.phi, tg);
ok = false;
for k = 0:20                               % no stable solution with these beliefs: closer to forecasts of the mean
    x = x0*(1 - k/20);
    [y, R, ok, C] = map(C, x);
    if ok
        break
    end
end
if ~ok
    fail('the model has no unique stable solution with the beliefs from which the iteration starts');
end

err = distance(x, y);
best = err;
still = 0;                                 % iterations without progress, at the level of rounding
step = 1;
H = zeros(numel(x), 0);                    % last changes of x and of y - x
D = H;
it = 0;
while ~(err <= 1e-13 || err <= 1e-10 && still >= 3)
    if it == 600
        if err <= 1e-10
            break
        end
        fail(sprintf('the iteration does not settle (distance %.2g after %d iterations)', err, it));
    end
    it = it + 1;
    r = y - x;
    [xl, rl] = deal(x, r);
    ok = false;
    mixed = false;
    if ~isempty(D) && err < 1e-2
        g = (D'*D + 1e-14*max(sum(D.^2, 1))*eye(size(D, 2))) \ (D'*r);
        z = y - (H + D)*g;
        if all(isfinite(z))
            [yz, Rz, ok, C] = map(C, z);
            mixed = ok && distance(z, yz) < 2*err;
        end
        if ~mixed                          % the combination was no good: a plain step
            H = H(:, []);
            D = D(:, []);
        end
    end
    if ~mixed
        z = xl + step*rl;
        [yz, Rz, ok, C] = map(C, z);
        for k = 1:12
            if ok
                break
            end
            z = (z + xl)/2;                % no stable solution there: a shorter step
            [yz, Rz, ok, C] = map(C, z);
            if ok
                step = max(step/2, 0.02);
            end
        end
        if ~ok
            fail('the iteration leads to beliefs for which the model has no unique stable solution');
        end
    end
    x = z;
    y = yz;
    R = Rz;
    r = y - x;
    turn = r'*rl/max(norm(r)*norm(rl), realmin);
    if turn < -0.2
        step = max(step/2, 0.02);
    elseif turn > 0.5
        step = min(step*1.5, 1);
    end
    H = [H(:, max(1, end-3):end), x - xl];
    D = [D(:, max(1, end-3):end), r - rl];
    err = distance(x, y);
    if err < 0.5*best
        still = 0;
    else
        still = still + 1;
    end
    best = min(best, err);
end
phi = unpack(x, tg, n);
info = struct('iterations', it, 'distance', err, 'n_solve', C.n_solve);
end


% =========================================================================
function [y, R, ok, C] = map(C, x)
% the projection coefficients y = T(x) and the moments of the regressors in the economy with beliefs x
y = [];
R = [];
C.n_solve = C.n_solve + 1;
P = hetlearn.engine.facility('params', C.ctx.sys, unpack(x, C.tg, C.n), C.ctx.learnVars, C.n1m);
ok = false;
try
    [m, solved, ~, si] = hetlearn.engine.solve_model(assign(C.m, P), C.ctx.spec);
    if ~solved || si.backward
        return
    end
    [p, R] = projections(C.ctx, m);
catch
    return
end
y = pack(p, C.tg);
ok = all(isfinite(y));
end


function [phi, R] = projections(ctx, m)
% The regressions of every PLM equation at the moments of the solved model m. The means are those of the model as
% it was loaded: beliefs that agree with these means in one iterate do so in the next.
if ~hetlearn.engine.ntypes('on', ctx)
    [phi, R] = hetlearn.init.re_moments(m, ctx.sys);
    return
end
phi = struct();
R = struct();
for j = 1:numel(ctx.nt.types)
    t = ctx.nt.types(j);
    if isempty(t.sys)
        continue
    end
    [p, r] = hetlearn.init.re_moments(m, t.sys);
    for q = 1:numel(t.sys.eq)
        k = [t.sys.eq(q).target '__' t.name];
        phi.(k) = p.(t.sys.eq(q).target);
        R.(k) = r.(t.sys.eq(q).target);
    end
end
end


function x = pack(phi, tg)
x = cellfun(@(t) phi.(t)(:), tg, 'UniformOutput', false);
x = vertcat(x{:});
end


function phi = unpack(x, tg, n)
phi = struct();
last = cumsum(n);
for i = 1:numel(tg)
    phi.(tg{i}) = x(last(i)-n(i)+1:last(i));
end
end


function d = distance(x, y)
d = max(abs(y - x)./(1 + abs(x)));
end


function fail(why)
error('hetlearn:init:equilibrium', ['beliefs.init.method = ''equilibrium'': no learning equilibrium found at the initial ' ...
    'shares: %s.'], why);
end
