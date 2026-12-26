function ref = option_path(name)
%OPTION_PATH  The place of an estimated option in the option tree.
%
%   ref = hetlearn.estimation.option_path(name)
%
%   Input
%     name  path of a number in gain, switching, shares, beliefs.kf, beliefs.social or expectations.transforms,
%           e.g. 'gain.value', 'gain.by_var.pinf', 'beliefs.kf.rho', 'expectations.transforms(1).value'
%
%   Output
%     ref   index for subsref and subsasgn; [] if name is no such path
%
%   See also hetlearn.estimation.problem.

ref = struct('type', {}, 'subs', {});
roots = {'gain.', 'switching.', 'shares.', 'beliefs.kf.', 'beliefs.social.', 'expectations.transforms('};
if ~any(cellfun(@(r) startsWith(name, r), roots))
    ref = [];
    return
end
for c = strsplit(name, '.')
    t = regexp(c{1}, '^([A-Za-z]\w*)(\(\d+\))?$', 'tokens', 'once');
    if isempty(t)
        ref = [];
        return
    end
    ref(end+1) = struct('type', '.', 'subs', t{1}); %#ok<AGROW>
    if numel(t) > 1 && ~isempty(t{2})
        ref(end+1) = struct('type', '()', 'subs', {{str2double(t{2}(2:end-1))}}); %#ok<AGROW>
    end
end
end
