function [first, last, t0] = sample(opts, spec)
%SAMPLE  Quarters of an estimation.
%
%   [first, last, t0] = hetlearn.estimation.sample(opts, spec)
%
%   Inputs
%     opts  merged options (hetlearn.load_options)
%     spec  model package (hetlearn.load_spec)
%
%   Outputs
%     first, last  first and last quarter that the filter reads: estimation.sample or,
%                  when that is empty, spec.filter_range with history.start as its
%                  first quarter if set, as in hetlearn.run
%     t0           first quarter of the likelihood, in which learning starts: first +
%                  estimation.presample
%
%   See also hetlearn.estimation.problem, hetlearn.at_estimates.

e = opts.estimation;
if ~isempty(e.sample)
    first = e.sample(1);
    last = e.sample(2);
else
    if isempty(spec.filter_range)
        error('hetlearn:estimation:problem', 'Set estimation.sample: model %s has no filter_range.', spec.name);
    end
    r = hetlearn.util.to_dates(spec.filter_range);
    first = r(1);
    last = r(end);
    if ~isempty(opts.history.start)
        first = opts.history.start(1);
    end
end
t0 = first + e.presample;
end
