function [d, txt] = stage_checks(c, what)
%STAGE_CHECKS  Runs that start from a stored state = direct runs (used by test_learning_rules and test_heuristics).
%
%   [d, txt] = stage_checks(c, what)
%
%   c is a scenario of the toy New Keynesian model (tests/toy_nk); what a cellstr of
%     'density'     draws of the shocks e_g and e_u: the paths, beliefs and shares of every draw = a run with the
%                   shocks of the draw added
%     'decompose'   shock decomposition: the components add up, and the recorded beliefs and shares rebuild the paths
%     'inversion'   hetlearn.evaluate on the inversion history: the forecasts from three origins, which start from the
%                   states of one inversion, = a run for each origin
%     'ramsey'      policy.mode 'ramsey': loss with a continuation from the last state = loss of the longer forecast
%   d holds the largest difference for each of them, txt the same as text.

run = @(q) hetlearn.run(q, 'save', false, 'quiet', true);
d = NaN(1, numel(what));
for k = 1:numel(what)
    q = c;
    switch what{k}
        case 'density'
            q.density = struct('enabled', true, 'shocks', {{'e_g', 'e_u'}}, 'ndraws', 2, 'seed', 1, 'keep_draws', true);
            r = run(q);
            D = r.density.draws;
            hz = r.dates.horizon;
            d(k) = 0;
            nb = 0;
            for j = 1:size(D.shocks, 3)
                q = c;
                q.id = sprintf('%s_draw%d', c.id, j);
                if ~isfield(q, 'shocks')
                    q.shocks.add = {};
                end
                q.shocks.add = [q.shocks.add, {{'e_g', hz, D.shocks(:, 1, j)}, {'e_u', hz, D.shocks(:, 2, j)}}];
                rj = run(q);
                for x = reshape(fieldnames(D.series), 1, [])
                    y = recorded(rj, x{1}, hz);
                    if ~isempty(y)
                        d(k) = max(d(k), max(abs(D.series.(x{1})(:, j) - y)));
                        nb = nb + ~isfield(rj.paths, x{1});
                    end
                end
            end
            assert(nb > 0, 'no belief or share among the series of the draws');
        case 'decompose'
            r = run(q);
            D = hetlearn.decompose(r, {'pie', 'y'}, [], struct('save', false, 'quiet', true));
            d(k) = max(D.check.additivity_maxerr, D.check.recon_maxerr);
        case 'inversion'
            q.history.mode = 'inversion';
            q.id = [c.id '_inversion'];
            origins = [qq(2019, 1), qq(2020, 4)];
            E = hetlearn.evaluate('stages', {q}, origins, struct('horizon', 4, 'quiet', true, 'realtime', false, 'save', false));
            assert(size(E.settings.failures, 1) == 0, 'a run of the evaluation failed');
            q.shocks = struct('source', 'none');
            q.forecast.horizon = 4;
            od = hetlearn.util.to_dates(origins);
            d(k) = 0;
            for i = [1, numel(od) - 3, numel(od)]
                q.forecast.origin = od(i);
                r = run(q);
                for x = 1:numel(E.observables)
                    f = reshape(r.paths.(E.observables{x})(od(i) + (1:4)), 1, []);
                    d(k) = max(d(k), max(abs(f - E.forecasts.(q.id)(i, :, x))));
                end
            end
        case 'ramsey'
            if isfield(q, 'shocks')
                q = rmfield(q, 'shocks');
            end
            q.policy.mode = 'ramsey';
            q.policy.loss_horizon = 30;
            q.forecast.horizon = 8;
            q.id = [c.id '_continued'];
            r1 = run(q);
            q.policy.loss_horizon = [];
            q.forecast.horizon = 30;
            q.id = [c.id '_long'];
            r2 = run(q);
            assert(r1.loss.continuation, 'the loss has no continuation');
            d(k) = abs(r1.loss.total - r2.loss.total)/max(1, abs(r2.loss.total));
        otherwise
            error('test:stage_checks', 'unknown check %s', what{k});
    end
end
txt = strjoin(arrayfun(@(k) sprintf('%s %.2g', what{k}, d(k)), 1:numel(what), 'UniformOutput', false), ', ');
end


function y = recorded(r, x, hz)
% a series of the run by the name it has among the draws: a path, a belief or gain, or a share n_<type>_<variable>
y = [];
if isfield(r.paths, x)
    y = r.paths.(x)(hz);
    return
end
for v = reshape(fieldnames(r.learning), 1, [])
    L = r.learning.(v{1});
    n = regexprep(x, ['_' v{1} '$'], '');
    if isfield(L, x) && isa(L.(x), 'Series')
        y = L.(x)(hz);
    elseif ~strcmp(n, x) && isfield(L, n) && isa(L.(n), 'Series')
        y = L.(n)(hz);
    end
    if ~isempty(y)
        return
    end
end
end
