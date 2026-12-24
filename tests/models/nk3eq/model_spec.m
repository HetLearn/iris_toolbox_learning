function spec = model_spec()
%MODEL_SPEC  Package contract (DESIGN 2) of the three-equation model without lags.
%
%   No database: the package is only loaded (hetlearn.load_model), never filtered.
spec = struct();
spec.name = 'nk3eq';
spec.folder = fileparts(mfilename('fullpath'));
spec.model_file = 'nk3eq.model';
spec.params = 'nk3eq_params';
spec.sstate = '';
spec.linear = true;
spec.assign = struct();
spec.database = '';
spec.filter_range = [];
spec.observables = {};
spec.report = struct();
end
