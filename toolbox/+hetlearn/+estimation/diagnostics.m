function D = diagnostics(X)
%DIAGNOSTICS  Convergence of Markov chains: split R-hat and effective sample size.
%
%   D = hetlearn.estimation.diagnostics(X)
%
%   Input
%     X   draws x chains x parameters, after the burn-in
%
%   Output D, rows by parameter
%     .rhat   split R-hat: variation between and within the halves of the chains;
%             1 when they have the same distribution. Values above 1.01 to 1.05
%             say that the chains are too short. It is the larger of two values: one
%             for the draws, which finds chains around different centers, and one for
%             their distances from the median, which finds chains with different
%             spreads
%     .ess    effective number of independent draws, for the center of the
%             distribution; its tails are known less precisely
%
%   Both use the ranks of the draws, mapped to normal quantiles (Vehtari, Gelman,
%   Simpson, Carpenter and Buerkner, 2021, Bayesian Analysis 16(2)), so that they
%   also work for distributions with thick tails. The effective sample size sums
%   the autocorrelations by Geyer's (1992) initial monotone sequence.
%
%   See also hetlearn.estimation.metropolis.

[n, ~, np] = size(X);
D = struct('rhat', NaN(np, 1), 'ess', NaN(np, 1));
h = floor(n/2);
if h < 4
    return
end
for i = 1:np
    x = [X(1:h, :, i), X(n-h+1:n, :, i)];
    if all(x(:) == x(1))
        continue
    end
    z = normal_ranks(x);
    [r1, W, B] = split_rhat(z);
    r2 = split_rhat(normal_ranks(abs(x - median(x(:)))));
    D.rhat(i) = max(r1, r2);
    D.ess(i) = sample_size(z, W, B);
end
end


function [r, W, B] = split_rhat(z)
h = size(z, 1);
W = mean(var(z, 0, 1));
B = var(mean(z, 1));                       % between, per draw
r = sqrt(((h - 1)/h*W + B)/W);
end


function z = normal_ranks(x)
[~, ~, g] = unique(x(:));                  % equal draws (rejected proposals) share their mean rank
c = accumarray(g, 1);
last = cumsum(c);
r = last(g) - (c(g) - 1)/2;
p = (r - 3/8)/(numel(x) + 1/4);
z = reshape(-sqrt(2)*erfcinv(2*p), size(x));
end


function e = sample_size(z, W, B)
[n, m] = size(z);
y = z - mean(z, 1);
nf = 2^nextpow2(2*n);
F = fft(y, nf);
a = real(ifft(F.*conj(F)));
g = mean(a(1:n, :), 2)/n;                  % autocovariances, mean over the chains
V = (n - 1)/n*W + B;
rho = 1 - (W - g*n/(n - 1))/V;
rho(1) = 1;
s = 0;
prev = Inf;
for k = 1:2:n-1                            % pairs of lags: positive and falling
    p = rho(k) + rho(k + 1);
    if ~(p > 0)
        break
    end
    prev = min(prev, p);
    s = s + prev;
end
e = min(n*m/max(2*s - 1, 1/log10(n*m)), n*m*log10(n*m));
end
