function spec = model_spec()
%MODEL_SPEC  Package contract (DESIGN 2) of the three-equation model with a history-dependent target.
%
%   No database: the package is only loaded (hetlearn.load_model), never filtered.
spec = struct();
spec.name = 'nk3_targets';
spec.folder = fileparts(mfilename('fullpath'));
spec.model_file = 'nk3_targets.model';
spec.params = 'nk3_targets_params';
spec.sstate = '';
spec.linear = true;
spec.assign = struct();
spec.database = '';
spec.filter_range = [];
spec.observables = {};
spec.report = struct();
end
