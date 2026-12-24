function spec = model_spec()
%MODEL_SPEC  Package contract (DESIGN 2) of the asset market in tests/test_heuristics.m and tests/test_level_types.m.
%
%   No database: the package is only loaded (hetlearn.load_model), never filtered.
spec = struct();
spec.name = 'asset_market';
spec.folder = fileparts(mfilename('fullpath'));
spec.model_file = 'asset_market.model';
spec.params = 'asset_market_params';
spec.sstate = '';
spec.linear = true;
spec.assign = struct();
spec.database = '';
spec.filter_range = [];
spec.observables = {};
spec.report = struct();
end
