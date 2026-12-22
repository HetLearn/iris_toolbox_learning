function C = metropolis(f, x0, lower, upper, S, varargin)
%METROPOLIS  One chain of the random-walk Metropolis-Hastings algorithm.
%
%   C = hetlearn.estimation.metropolis(f, x0, lower, upper, S)
%   C = hetlearn.estimation.metropolis(..., 'draws', 10000, 'burn', 0.5, 'acceptance', 0.33, ...
%           'seed', 0, 'chain', 1, 'file', '', 'key', '', 'every', 60, 'print', false)
%
%   Inputs
%     f       lp = f(x): log posterior density, -Inf where it is zero
%     x0      column, start
%     lower, upper  columns: proposals outside are rejected without evaluating f
%     S       covariance matrix for the first proposals (positive definite)
%   Options
%     'draws', 'burn'   number of draws and the share of them discarded
%     'acceptance'      acceptance rate that the scale of the proposals is set for
%     'seed', 'chain'   random numbers: chains with the same seed and different
%                       numbers have independent streams
%     'file', 'key'     file with the state of the chain, continued from when it holds
%                       the same key: an interrupted chain gives the same draws as an
%                       uninterrupted one
%     'every'           seconds between two writes of the file; it is also written at
%                       the end
%     'print'           one progress line per write
%
%   Output C
%     .draws, .value    draws x parameters and their log posterior densities, the
%                       burn-in included
%     .n_burn
%     .acceptance       acceptance rate after the burn-in
%     .scale, .covariance   of the proposals after the burn-in: normal with
%                       covariance scale^2 * covariance around the last draw
%     .n_eval, .runtime_s
%
%   The proposals adapt in the burn-in only, so the draws that are kept come from a
%   chain with fixed proposals. After every draw of the burn-in the log of the
%   scale moves by the difference between the acceptance probability and its
%   target, in steps that become smaller. After a quarter and after half of the
%   burn-in the covariance is replaced by the one of the draws made since the last
%   change, averaged with the previous one (which counts as 10 draws per
%   parameter).
%
%   See also hetlearn.estimate, hetlearn.estimation.diagnostics.

ip = inputParser;
ip.addParameter('draws', 10000);
ip.addParameter('burn', 0.5);
ip.addParameter('acceptance', 0.33);
ip.addParameter('seed', 0);
ip.addParameter('chain', 1);
ip.addParameter('file', '');
ip.addParameter('key', '');
ip.addParameter('every', 60);
ip.addParameter('print', false);
ip.parse(varargin{:});
o = ip.Results;
x0 = x0(:);
n = numel(x0);
N = o.draws;
nb = floor(o.burn*N);
change = [floor(nb/4), floor(nb/2)];
t0 = tic;
st = [];
if ~isempty(o.file) && exist(o.file, 'file') == 2
    L = load(o.file);
    if isfield(L, 'st') && strcmp(L.st.key, o.key)
        st = L.st;
    end
end
rs = RandStream('mlfg6331_64', 'Seed', o.seed);
rs.Substream = o.chain;
if isempty(st)
    v = f(x0);
    if ~isfinite(v)
        error('hetlearn:estimation:metropolis', 'The log posterior density has no value at the start of the chain.');
    end
    st = struct('key', o.key, 'k', 0, 'x', x0, 'v', v, 'X', NaN(N, n), 'V', NaN(N, 1), 'S', (S + S')/2, ...
        'ls', log(2.38/sqrt(n)), 'since', 0, 'acc', 0, 'n_eval', 1, 'time', 0, 'rs', rs.State);
else
    rs.State = st.rs;
end
[Lc, p] = chol(st.S, 'lower');
if p ~= 0
    error('hetlearn:estimation:metropolis', 'The covariance matrix of the proposals is not positive definite.');
end
written = 0;
while st.k < N
    st.k = st.k + 1;
    k = st.k;
    y = st.x + exp(st.ls)*(Lc*randn(rs, n, 1));
    u = rand(rs);                          % drawn in any case: the stream does not depend on the outcome
    a = 0;
    if all(y >= lower & y <= upper)
        w = f(y);
        st.n_eval = st.n_eval + 1;
        a = min(1, exp(w - st.v));
        if u < a
            st.x = y;
            st.v = w;
            if k > nb
                st.acc = st.acc + 1;
            end
        end
    end
    st.X(k, :) = st.x';
    st.V(k) = st.v;
    if k <= nb
        j = k - st.since;
        st.ls = st.ls + (a - o.acceptance)*min(1, 10/(10 + j)^0.7);
        if any(k == change)
            Y = st.X(st.since+1:k, :);
            q = size(Y, 1);
            st.S = (q*cov(Y) + 10*n*st.S)/(q + 10*n);
            Lc = chol(st.S, 'lower');
            st.since = k;
            st.ls = log(2.38/sqrt(n));
        end
    end
    if ~isempty(o.file) && (k == N || toc(t0) - written > o.every)
        s0 = st;
        s0.time = st.time + toc(t0);
        s0.rs = rs.State;
        hetlearn.util.save_mat(o.file, struct('st', s0));
        written = toc(t0);
        if o.print
            fprintf('    chain %d: %d of %d draws, log posterior %.3f, %.0f s\n', o.chain, k, N, st.v, s0.time);
        end
    end
end
C = struct('draws', st.X, 'value', st.V, 'n_burn', nb, 'acceptance', st.acc/max(1, N - nb), 'scale', exp(st.ls), ...
    'covariance', st.S, 'n_eval', st.n_eval, 'runtime_s', st.time + toc(t0));
end
