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
%   when it does not. Close to the equilibrium, or after 30 steps, the last steps are
%   combined (Anderson acceleration). PLMs with many nearly collinear variables need very
%   many of these; after 20 of them the derivatives of T are computed at the best point,
%   and Newton steps follow, in which every step corrects the derivatives (Broyden). If
%   that does not end at an equilibrium, the path of learning goes on from where the first
%   combined step left it. With several equilibria the result is the one that this leads to;
%   it can be one that learning would leave.
%   An error (hetlearn:init:equilibrium) says that there is none: the path leads to beliefs
%   for which the model has no unique stable solution, or does not settle.
%
%   See also hetlearn.init.re_moments, hetlearn.engine.state_init.

tg = {ctx.sys.eq.target};
n = cellfun(@(t) numel(S.phi.(t)), tg);
n1m = hetlearn.engine.shares_for_mode(ctx, S);
ws = warning('off', 'all');                % trial solves outside the stable region
back = onCleanup(@() warning(ws));
n_solve = 0;
x = []; y = []; Rx = [];                   % the last beliefs, T(x) and the moments of their economy
xb = []; Rb = []; yb = [];                 % those with the smallest distance between x and T(x)
[err, low, half] = deal(Inf);              % the last distance, the smallest one, the one that counts as progress when halved
still = 0;                                 % steps without such progress

x0 = pack(S.phi, tg);
for k = 0:20                               % no stable solution with these beliefs: closer to forecasts of the mean
    z = x0*(1 - k/20);
    [t, Rt, ok] = map(z);
    if ok
        break
    end
end
if ~ok
    fail('the model has no unique stable solution with the beliefs from which the iteration starts');
end
arrived(z, t, Rt);
still = 0;

step = 1;
H = zeros(numel(x), 0);                    % last changes of x and of y - x
D = H;
combine = false;                           % the last steps are combined
[plain, combined, first, more] = deal(0, 0, 0, 40);
path = {};
it = 0;
while ~(low <= 1e-13 || low <= 1e-10 && still >= 3)      % the second: down to rounding
    if it == 1000
        if low <= 1e-10
            break
        end
        fail(sprintf('the iteration does not settle (distance %.2g after %d iterations)', low, it));
    end
    it = it + 1;
    if ~combine && plain >= first && (err < 1e-2 || plain >= 30)
        combine = true;
        combined = 0;
        path = {x, y, Rx};
    end
    combined = combined + combine;
    if combined > 20
        if newton()
            break
        end
        to_path();
        continue
    end
    r = y - x;
    mixed = false;
    if combine && ~isempty(D)
        g = (D'*D + 1e-14*max(sum(D.^2, 1))*eye(size(D, 2))) \ (D'*r);
        z = y - (H + D)*g;
        mixed = all(isfinite(z));
    end
    if ~mixed
        z = x + step*r;
    end
    [xl, rl] = deal(x, r);
    [t, Rt, ok] = map(z);
    if mixed && ~(ok && distance(z, t) < 2*err)          % the combination was no good: a plain step
        H = H(:, []);
        D = D(:, []);
        z = xl + step*rl;
        [t, Rt, ok] = map(z);
    end
    for k = 1:12
        if ok
            break
        end
        z = (z + xl)/2;                    % no stable solution there: a shorter step
        [t, Rt, ok] = map(z);
        if ok
            step = max(step/2, 0.02);
        end
    end
    if ~ok
        if ~combine
            fail('the iteration leads to beliefs for which the model has no unique stable solution');
        end
        to_path();
        continue
    end
    arrived(z, t, Rt);
    plain = plain + ~combine;
    r = y - x;
    turn = r'*rl/max(norm(r)*norm(rl), realmin);
    if turn < -0.2
        step = max(step/2, 0.02);
    elseif turn > 0.5
        step = min(step*1.5, 1);
    end
    H = [H(:, max(1, end-6):end), x - xl];
    D = [D(:, max(1, end-6):end), r - rl];
end
phi = unpack(xb, tg, n);
R = Rb;
info = struct('iterations', it, 'distance', low, 'n_solve', n_solve);

    function arrived(a, e, Ra)
        % a new point: beliefs a with T(a) = e
        x = a;
        y = e;
        Rx = Ra;
        err = distance(x, y);
        if err < 0.5*half
            still = 0;
        else
            still = still + 1;
        end
        half = min(half, err);
        if err < low
            low = err;
            xb = x;
            yb = y;
            Rb = Rx;
        end
    end

    function to_path()
        % back to the path of learning; combined steps again after some more plain ones
        combine = false;
        combined = 0;
        first = plain + more;
        more = 2*more;
        H = H(:, []);
        D = D(:, []);
        [low, half] = deal(Inf);
        arrived(path{:});
        still = 0;
    end

    function found = newton()
        % Newton steps from the best point; B: the inverse of the derivative of x - T(x)
        found = false;
        N = numel(xb);
        J = eye(N);
        for q = 1:N
            h = 1e-6*(1 + abs(xb(q)));
            for sgn = [1 -1]
                a = xb;
                a(q) = a(q) + sgn*h;
                [e, ~, good] = map(a);
                if good
                    break
                end
            end
            if ~good
                return
            end
            J(:, q) = J(:, q) - (e - yb)/(sgn*h);
        end
        if rcond(J) < 1e-15
            return
        end
        B = inv(J);
        [x, y, Rx, err, still] = deal(xb, yb, Rb, low, 0);
        for q = 1:40
            d = B*(y - x);
            for h = 1:6                    % a step that goes too far is halved
                [e, Re, good] = map(x + d);
                good = good && (distance(x + d, e) < 2*err || err < 1e-7);
                if good
                    break
                end
                d = d/2;
            end
            if ~good
                return
            end
            a = x + d;
            u = B*((a - e) - (x - y));
            c = d'*u;
            if abs(c) > realmin
                B = B + (d - u)*(d'*B)/c;
            end
            arrived(a, e, Re);
            if low <= 1e-13 || low <= 1e-10 && still >= 3 || low <= 1e-8 && still >= 4
                found = true;
                return
            end
        end
    end

    function [e, Re, good] = map(a)
        % the projection coefficients e = T(a) and the moments of the regressors in the economy with beliefs a
        e = [];
        Re = [];
        good = false;
        n_solve = n_solve + 1;
        b = unpack(a, tg, n);
        lev = [];
        if hetlearn.engine.levels('on', ctx)       % level-k agents forecast from the beliefs of level 0
            [lev, why] = hetlearn.engine.levels('at', ctx, b);
            if ~isempty(why)
                return
            end
        end
        P = hetlearn.engine.facility('params', ctx.sys, b, ctx.learnVars, n1m, lev);
        try
            [ma, solved, ~, si] = hetlearn.engine.solve_model(assign(m, P), ctx.spec);
            if ~solved || si.backward
                return
            end
            [p, Re] = projections(ctx, ma);
        catch
            return
        end
        e = pack(p, tg);
        good = all(isfinite(e));
    end
end


% =========================================================================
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
