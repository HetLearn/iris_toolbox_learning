function build_hs2016_database()
%BUILD_HS2016_DATABASE  The estimation data of Herbst and Schorfheide (2016) as a databank of this package.
%
%   build_hs2016_database()
%
%   Reads ../estimation/hs2016/us.txt, the data file of the book's replication
%   code: 80 rows, 1983Q1-2002Q4, columns output growth per capita (% q/q), CPI
%   inflation (% a year) and the federal funds rate (% a year). Writes
%   as07_hs2016.csv with the names of the package's observables (dy, pinfobs,
%   robs). The numbers are not changed. Used by scenarios/as07/estimation/.
%   Needs IRIS on the path.

here = fileparts(mfilename('fullpath'));
X = load(fullfile(here, '..', 'estimation', 'hs2016', 'us.txt'), '-ascii');
assert(isequal(size(X), [80, 3]), 'us.txt: %d x %d, expected 80 x 3.', size(X, 1), size(X, 2));
r = qq(1983, 1):qq(2002, 4);
d = struct('dy', Series(r, X(:, 1)), 'pinfobs', Series(r, X(:, 2)), 'robs', Series(r, X(:, 3)));
f = fullfile(here, 'as07_hs2016.csv');
databank.toCSV(d, f, Inf, 'decimals', 10);
b = databank.fromCSV(f);
for v = {'dy', 'pinfobs', 'robs'}
    e = max(abs(b.(v{1})(r) - d.(v{1})(r)));
    assert(e < 1e-9, '%s changed by %.2g when written and read again.', v{1}, e);
end
fprintf('as07_hs2016.csv: %d quarters, %s-%s\n', numel(r), dat2char(r(1)), dat2char(r(end)));
end
