function spec = model_spec()
%MODEL_SPEC  Package contract (DESIGN 2) of the model with stagnation and forward guidance in tests/test_level_types.m.
%
%   No database: the package is only loaded (hetlearn.load_model), never filtered.
spec = struct();
spec.name = 'guidance';
spec.folder = fileparts(mfilename('fullpath'));
spec.model_file = 'guidance.model';
spec.params = 'guidance_params';
spec.sstate = '';
spec.linear = true;
spec.assign = struct();
spec.database = '';
spec.filter_range = [];
spec.observables = {};
spec.report = struct();
end
