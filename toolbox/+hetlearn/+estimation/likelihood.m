function [ll, out] = likelihood(E, x)
%LIKELIHOOD  Log likelihood of a scenario's model at given parameter values.
%
%   [ll, out] = hetlearn.estimation.likelihood(E, x)
%
%   Inputs
%     E    hetlearn.estimation.problem
%     x    column of parameter values in the order of E.names
%
%   Outputs
%     ll   sum of the log densities of the one-step prediction errors over
%          E.loglik_start .. E.last; -Inf if the model has no likelihood at x
%     out  struct
%            .reason     '' or why there is no likelihood
%            .error      the error behind it, [] if none
%            .signature  the quarters in which the projection facility acted, as
%                        text: the likelihood is a smooth function of x only as
%                        long as this stays the same
%            .llt        log density by quarter over E.dates (0 without data)
%            .err        prediction errors (rows = E.observables)
%            .events     events of the run (projection facility)
%
%   Every evaluation assigns the values, solves the rational-expectations model
%   for the agents' forecasting rules and the initial beliefs, and runs the
%   Kalman filter with the actual law of motion of each quarter. The code is the
%   one of hetlearn.run with history.mode = 'kalman'.
%
%   A model without a unique stable solution at x, or whose law of motion the
%   projection facility cannot keep stable from the first quarter on, has
%   likelihood zero.
%
%   See also hetlearn.estimation.posterior, hetlearn.engine.kalman_history.

ll = -Inf;
out = struct('reason', '', 'error', [], 'signature', '', 'llt', [], 'err', [], 'events', []);
opts = hetlearn.estimation.apply(E.opts, E.par, x);
ws = warning('off', 'all');                % singular matrices on the way to a rejected point
back = onCleanup(@() warning(ws));
try
    [m, info] = hetlearn.load_model(E.spec, opts, 'base', E.info);
    if E.rational
        [llt, ERR] = hetlearn.engine.kalman_history('constant', m, E.G);
        ev = [];
    else
        ctx = E.ctx;
        ctx.opts = opts;
        ctx.info = info;
        if ~isempty(E.fast)
            [F, ok] = hetlearn.engine.fast_solver('values', E.fast, m);
            if ~ok                         % an estimated transform changes how the forecasts enter the model
                F = hetlearn.engine.fast_solver('setup', m, E.fast.names);
            end
            ctx.fast = F;
        end                                % ctx.fast = [] (hetlearn.estimation.problem): IRIS solves every quarter
        u = userdata(m);
        u.hetlearn_step = 'fast';
        m = userdata(m, u);
        [S, ctx] = hetlearn.engine.state_init(ctx, m, E.H);     % ctx.nt holds the gains of the agent types
        ctx.likelihood = E.G;
        [~, ~, ev, ~, h] = hetlearn.engine.kalman_history(ctx, S, E.H, [], m);
        llt = h.kalman.llt;
        ERR = h.kalman.err;
    end
catch err
    out.error = err;
    out.reason = reason_of(err);
    return
end
v = sum(llt(E.G.nPre+1:end));
if ~isfinite(v) || ~isreal(v)
    out.reason = 'the log likelihood is not a finite number';
    return
end
ll = v;
out.llt = llt;
out.err = ERR;
if ~isempty(ev)
    out.events = ev;
    out.signature = strjoin(arrayfun(@(q) sprintf('%s@%g:%s', q.type, q.date, q.variable), ev, ...
        'UniformOutput', false), ';');
end
end


function s = reason_of(err)
switch err.identifier
    case {'hetlearn:load_model:solveFailed', 'hetlearn:anchor:solve'}
        s = 'no unique stable rational-expectations solution';
    case 'hetlearn:init:equilibrium'
        s = 'no learning equilibrium found for the initial beliefs';
    case 'hetlearn:engine:almUnstable'
        s = 'no stable law of motion with the initial beliefs and shares';
    case 'hetlearn:engine:levelNoSolution'
        s = 'no stable law of motion in an economy of level-k agents';
    case 'hetlearn:engine:noSolution'
        s = 'no solution in some quarter (projection.facility = ''none'')';
    case 'hetlearn:engine:kalman'
        s = 'the filter stopped';
    otherwise
        s = ['error ' err.identifier];
end
end
