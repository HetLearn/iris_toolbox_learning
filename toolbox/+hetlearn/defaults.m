function o = defaults()
%DEFAULTS  Full HetLearn option tree with default values (DESIGN sec. 6.3).
%
%   o = hetlearn.defaults()
%
%   Output
%     o   struct, the complete option tree. Every option a scenario file or
%         config/master_options.m may set is a field of this tree; any other
%         field name is rejected by hetlearn.load_options.
%
%   Precedence: hetlearn.defaults() < config/master_options.m < scenario cfg.
%
%   Defaults that mean "resolved later by the engine":
%     forecast.origin = []         must be set by the scenario
%     beliefs.init.date = []       first filter date + 4 quarters
%     beliefs.init.training_range = []   required for method 'training_ols'
%     shares.master = {}           required for shares.structure 'universal'
%     shares.fixed_n2 = []         required for mode 'fixed_shares'
%     shocks.range = []            the forecast horizon
%     report.variables = {}        reserved; no toolbox code reads it
%     gain.koz.gamma0 = []         gain.value (per_variable: gain.by_var.<x> where set)
%     gain.koz.master = ''         the first learning variable (structure 'common')
%
%   Free-form subtrees (merged without name checks by load_options):
%     param_values, beliefs.init.values, beliefs.plm.by_var,
%     beliefs.plm.derived (checked to hold strings), beliefs.social.by_var, gain.by_var,
%     shares.fixed_n2 (when a struct), shocks.add, report.
%
%   Replaced as a whole, not merged (the scenario's value replaces the
%   master's or the default): conditions (a struct array, validated by
%   load_options), policy.loss, and the BR options listed below.
%
%   Bounded-rationality extensions (the options marked "BR" below, used by
%   the thirteen further expectation rules of scenarios/sw07/br_portfolio/).
%   Every one defaults to off, so results are unchanged. load_options validates them; the engine reads all of them.
%   Not supported with N agent types or forecast transforms (an error
%   naming the combination): policy.mode = 'ramsey' and history.mode =
%   'inversion'. docs/USER_GUIDE.md (expectation rules) has examples.
%   Replaced as a whole, not merged: expectations.types,
%   expectations.transforms, shares.init, shares.fixed.
%
%   See also hetlearn.load_options.

o = struct();

% Identification
o.id = '';
o.title = '';
o.description = '';
o.model = '';
o.model_params = '';           % parameter function of the model package for this run, e.g. 'sw07_params_original';
                               %   '' = the package's spec.params (must be a .m file in the package folder)
o.param_values = struct();     % free-form: values of single model parameters for this run, on top of that function,
                               %   e.g. struct('kappa', 0.05, 'std_eps_r', 0.2); a name must be in the model

% Forecast
o.forecast = struct( ...
    'origin', [], ...          % date: last period of data used
    'horizon', 16);            % number of forecast periods

% Expectations
o.expectations = struct( ...
    'mode', 'rational', ...    % 'rational' | 'learning' | 'fixed_shares' | 'switching'
    'variables', {{}}, ...     % cellstr of forward-looking variables, or 'all'
    're_variant', 'anchored', ...  % 'anchored' | 'model_consistent' (DESIGN 11)
    're_info', 'current');     % RE agents' information set for the learning variables: 'current' (E_t x_{t+1})
                               %   | 'lagged' (E_{t-1} x_{t+1}, the RE counterpart of beliefs.info = 'lagged'; DESIGN 19)
% BR, N agent types. Empty = off: the two types RE and BR on the two-type code path. One struct per
% type (a struct array or a cell array of structs); name and kind are required:
%   name       letters and digits, starting with a letter ('RE', 'BR', 'TB', 'IO'): suffix of the forecast
%              x_exp1_<name> and the share n_<name>_x; the type named 'RE' must be of kind 're'
%   kind       're' (the RE type only: expectations.re_variant, .re_info) | 'plm' (a learned PLM, as
%              x_exp1_BR: beliefs.plm, .info, .update, gain) | 'rule' (a linear rule, beliefs.info)
%              | 're_mean' (RE forecast plus a learned mean of its own error; beliefs.update, gain)
%              | 'level' (level-k: the forecast of the economy in which everybody is of level k - 1;
%              information as expectations.re_info)
%   rule       'rule' only, required: the expression, e.g. '0' or '0.65*x{-1} + 0.35*self{-1}', or
%              struct('expr', <expression>, 'params', struct of numbers); terms x (the variable), other
%              transition variables, self{-k} (the type's own forecast made k quarters earlier), mean (the mean
%              of x, learned with the type's gain), the constants in params; lags >= 1 under 'lagged' information
%   plm        'plm' only: the type's own PLM, a shorthand ('ar2') or the fields of beliefs.plm that
%              differ (a default also goes before an inherited by_var and var); [] = beliefs.plm
%   update     'plm', 're_mean' and rules with the term mean: 'rls' | 'sac' ('plm' only) | 'kf' | 'social' | 'fixed';
%              [] = beliefs.update ('rls' for a mean when beliefs.update is 'sac': the recursion is the same)
%   gain       the same types: the fields of gain that differ, e.g. struct('rule', 'decreasing') (a value also
%              goes before an inherited by_var and koz.gamma0); [] = gain
%   base       'level' only, required: the name of the type that is level 0, of any other kind (no rule with
%              self{-k}). A learned PLM must stay stationary there: projection.facility = 'plm_alm', or the
%              update 'fixed'
%   k          'level' only, required: the level, a whole number of 1 or more
% Every type forecasts every learning variable. No longer available: the fields variant, info, variables and
% cost, and the rule terms dn and re1(...).
o.expectations.types = struct('name', {}, 'kind', {}, 'rule', {}, 'plm', {}, 'update', {}, 'gain', {}, 'base', {}, 'k', {});
% BR, forecast transforms. Empty = off. One struct per transform:
%   kind      'multiplier' (m^h, h = 2 for t-1 information) | 'diagnostic' | 'myopia_anchoring'
%   types     'all' (also the model-consistent expectations outside the learning set) | type names;
%             [] = 'all'
%   scope     'learning' (the learning set) | 'all' (every forward-looking variable) | cellstr of
%             variables and 'x@<exact equation label>' entries; [] = 'learning'
%   exclude   cellstr of variables removed from the scope; [] = none
%   value     multiplier: m >= 0 (identity 1); diagnostic: theta (0); myopia_anchoring: [omega_f, b]
%             ([1 0])
% No longer available: kinds 'partial_adjustment' and 'wedge', the fields profile and factor.
o.expectations.transforms = struct('kind', {}, 'types', {}, 'scope', {}, 'exclude', {}, 'value', {});

% Beliefs
o.beliefs = struct();
o.beliefs.update = 'rls';      % 'rls' (least squares) | 'sac' (sample mean and autocorrelation, AR(1) PLMs) |
                               %   'kf' (Kalman filter, beliefs.kf) | 'social' (social learning, beliefs.social) |
                               %   'fixed' (beliefs never change)
o.beliefs.info = 'lagged';     % BR information set: 'lagged' (data up to t-1) | 'current' (period t, IJCB eq. 12)
o.beliefs.plm = struct( ...
    'default', 'ar1', ...      % 'ar1' | 'ar2' | 'ar1_noconst' | 'var1' (VAR(1) over the learning set)
    'by_var', struct(), ...    % free-form: by_var.<x>.regressors, .constant
    'derived', struct(), ...   % free-form: derived.<name> = 'linear expression' (DESIGN 12)
    'var', struct('variables', {{}}, ...   % VAR members: cellstr or 'learning'; {} = no VAR
        'lags', 1, 'constant', true));
o.beliefs.init = struct( ...
    'method', 're_moments', ...    % 're_moments' | 'equilibrium' | 'training_ols' | 'presample' | 'user'
    'date', [], ...                % [] = first filter date + 4 quarters
    'values', struct(), ...        % free-form: values.<x>.alpha/.beta/.phi/.R
    'training_range', []);
o.beliefs.kf = struct( ...     % beliefs.update = 'kf': Slobodyan and Wouters (2012); gain.* is not used
    'rho', 0.97, ...           % persistence of the coefficients around their initial values, in [0, 1] (1 = random walk)
    'sigma_v', 0.003, ...      % size of the shocks to the coefficients (g^2 with rho = 1: a constant gain g), >= 0
    'sigma_0', 0.03, ...       % uncertainty about the initial beliefs, > 0
    'errors', 'joint');        % forecast errors of the learned variables: 'joint' (their covariance matrix) |
                               %   'separate' (every equation filtered on its own)
o.beliefs.social = struct( ... % beliefs.update = 'social': Arifovic, Bullard and Kostyshyna (2013); gain.* is not used
    'agents', Inf, ...         % number of agents, even (300 in Grimaud, Salle and Vermandel 2025) | Inf: very many, whose
    ...                        %   beliefs follow a formula without random numbers (use it to estimate)
    'probability', 0.3, ...    % share of the agents who get news about a variable in a quarter, in (0, 1]
    'size', 0.3, ...           % size of the news: standard deviation of the change it makes in the forecast, > 0
    'by_var', struct(), ...    % free-form: by_var.<x> = size of the news about x
    'unit', 'error', ...       % unit of size: 'error' (standard deviation of the forecast errors at the initial beliefs) |
    ...                        %   'model' (the units of the model)
    'memory', 0.8, ...         % agents compare discounted squared errors: weight memory^k for k quarters ago, in [0, 1)
    'coefficients', 'all', ... % 'all' | 'constant' (the other PLM coefficients keep their initial values)
    'seed', 0);                % random numbers (finite number of agents only)

% Gain
o.gain = struct( ...
    'rule', 'constant', ...    % function hetlearn.gain.<rule>: 'constant' | 'koz' (endogenous, DESIGN 18)
    ...                        %   | 'decreasing' (g = 1/(t0 + t), t = 2 at the first update)
    'value', 0.0585, ...
    'by_var', struct());       % free-form: by_var.<x> = gain
o.gain.koz = struct( ...       % gain.rule = 'koz': Kostyshyna, Ozden and Zhang (2024), eq. (9)
    'mu', 0.001, ...           % step size of the gain process ("gain on the gain"), >= 0 (0 = constant)
    'gamma0', [], ...          % initial gain; [] = gain.value (per_variable: gain.by_var.<x> where set)
    'Rg0', 0, ...              % initial Rg (KOZ do not give one)
    'bounds', [0.001 0.25], ...    % [lower upper] projection interval of the gain, inside (0, 1]
    'error', 'rls', ...        % signed error: 'rls' (one-step PLM residual) | 'forecast' (x_t - f^BR_{t-1})
    'error_scale', 1, ...      % errors times this first (1 = the model's units, % per quarter)
    'structure', 'common', ... % 'common' (one process, KOZ fn. 7) | 'per_variable' (one per PLM equation)
    'master', '');             % common: '' = first learning variable; name or cellstr (mean of their errors)
o.gain.decreasing = struct( ...  % gain.rule = 'decreasing': the k-th update of an equation has gain 1/(t0 + k + 1)
    't0', 0);                   % >= 0; the initial beliefs count as t0 + 1 observations

% Shares
o.shares = struct( ...
    'structure', 'per_variable', ...   % 'per_variable' | 'universal'
    'master', {{}}, ...                % name or cellstr (universal only)
    'init_n2', 0.5, ...                % initial share of BR agents
    'fixed_n2', [], ...                % scalar or struct by variable (fixed_shares)
    'init', [], ...                    % BR, N types: struct by type name of initial
    ...                                %   shares in [0, 1], summing to 1 per share group; [] = init_n2 for RE/BR,
    ...                                %   equal shares otherwise; an unlisted RE type gets 0
    'fixed', []);                      % BR, N types, mode 'fixed_shares': struct by type name, as init;
                                       %   [] = fixed_n2 (the two-type shorthand)

% Switching (IJCB eqs. 14-15)
o.switching = struct( ...
    'rule', 'discrete_choice', ...  % 'discrete_choice' | BR 'bayes' (weights of Bayesian model averaging, .bayes)
    'intensity', 0.51, ...     % chi (IJCB estimate on quarterly data, % per quarter)
    'memory', 0.6, ...         % omega in [0, 1)
    'inertia', 0, ...          % BR: fraction of agents who keep their type whatever its fitness, in [0, 1)
    'performance', 'squared_error');  % BR: fitness from the 'squared_error' | the 'score' 100/(1 + |error|)
o.switching.bayes = struct( ...  % BR, switching.rule = 'bayes' (intensity, memory, inertia, performance not read)
    'forgetting', 1, ...       % in (0, 1]: 1 = Bayes' rule; below 1 old errors lose weight (dynamic model averaging)
    'prior_obs', 10);          % > 0: quarters of data that the initial variance of the errors counts for (the one of
                               %   RE forecasts); the types' own errors replace it over time
                               %   (no longer available: switching.costs, .fitness, .error_scale and
                               %   intensity 'model:bma')

% Projection facility
o.projection = struct( ...
    'facility', 'plm_alm');    % 'plm_alm' (PLM blocks, then the ALM) | 'alm' (ALM only) | 'none' (DESIGN 4.4)

% History stage
o.history = struct( ...
    'learn', true, ...
    'start', [], ...           % first quarter the filter reads, in every mode; [] = the first of spec.filter_range
    'mode', 're_smoother', ... % 're_smoother' | 'inversion' (DESIGN 15) | BR 'kalman' (time-varying Kalman filter of
    ...                        %   the ALM, one-step prediction errors)
    're_states', 'smoothed', ... % 're_smoother' only: RE agents' forecasts and learners' data from the two-sided
    ...                        %   smoother ('smoothed') or the one-sided filter x_{t|t}, data up to t ('filtered'; DESIGN 5.2)
    'realtime', false, ...     % true: RE filter on data up to the origin only (DESIGN 17)
    'inversion', struct( ...   % history.mode = 'inversion' only
        'start', [], ...       % [] = beliefs.init.date
        'shocks', {{}}), ...   % endogenized shocks; {} = every transition shock
    'kalman', struct( ...      % BR, history.mode = 'kalman' only
        'init', 'stochastic'));   % 'stochastic' (asymptotic distribution, as IRIS) | 'smoothed' (P0 = 0 at the
                                  %   RE-smoothed state before the start)

% Shocks over the forecast horizon
o.shocks = struct( ...
    'source', 'none', ...      % 'none' | 'smoothed'
    'range', [], ...
    'exclude', {{}}, ...
    'add', {{}});              % free-form: {{name, dates, values}, ...}

% Conditions (exogenize/endogenize pairs, DESIGN 5.5): empty struct array
o.conditions = struct('variable', {}, 'shock', {}, 'dates', {}, ...
    'values', {}, 'type', {}, 'reference', {});

% Density forecasts (DESIGN 14): shock draws on top of the scenario
o.density = struct( ...
    'enabled', false, ...
    'shocks', {{}}, ...        % cellstr of shocks drawn (required when enabled)
    'sigma', 'calibrated', ... % 'calibrated' (model std_<shock>) | 'smoothed'
    'sigma_range', [], ...     % [] = the filter range ('smoothed', 'bootstrap')
    'method', 'normal', ...    % 'normal' | 'bootstrap' (whole dates of smoothed shocks)
    'ndraws', 200, ...
    'seed', 0, ...
    'quantiles', [0.05 0.16 0.5 0.84 0.95], ...
    'range', [], ...           % [] = the horizon
    'keep_draws', false, ...
    'fast_path', true, ...     % 'rational' without conditions: one simulate per draw
    'demean', true);           % bootstrap: demean the smoothed shocks over sigma_range

% Engine: one-period step from the cached state-space solution or IRIS simulate
o.engine = struct( ...
    'step', 'fast', ...                % 'fast' (= IRIS to ~1e-12; 2-3x faster, ~20x with observables exogenized) | 'iris' (IRIS simulate)
    'conditions_weighting', 'std');    % more shocks than targets: min norm in std units ('std') | unweighted ('none')

% Monetary policy (DESIGN 13): the package's rule or Ramsey optimal policy
o.policy = struct( ...
    'mode', 'rule', ...            % 'rule' | 'ramsey' (needs spec.policy)
    'type', 'commitment', ...      % 'commitment' | 'discretion' (Ramsey only)
    'loss', struct('pinf', 1, 'ygap', 0.5, 'r', 0.1, 'dr', 0), ...  % weights by spec.policy.targets name; replaced, not merged
    'discount', [], ...            % [] = spec.policy.discount; or a number in (0, 1]
    'loss_horizon', []);           % [] = forecast.horizon; longer: zero-shock continuation

% Estimation (read by hetlearn.estimate only; docs/USER_GUIDE.md section 8)
o.estimation = struct( ...
    'params', {{}}, ...        % one row per estimated parameter: {name, prior, p1, p2, lower, upper, start}
    ...                        %   name   a model parameter ('kappa', 'std_eps_r') or the path of an option that holds a
    ...                        %          number ('gain.value', 'switching.intensity')
    ...                        %   prior  'normal' | 'gamma' | 'beta' | 'inv_gamma' (p1 = mean, p2 = standard deviation),
    ...                        %          'inv_gamma_scale' (p1 = scale s, p2 = degrees of freedom), 'uniform' (p1, p2 =
    ...                        %          the ends of the interval)
    ...                        %   lower, upper  bounds of the search and the draws; [] or left out = the prior's support
    ...                        %   start  start value of the search; [] or left out = the value of the run, or the prior mean
    ...                        %          when that value is outside the bounds
    'database', '', ...        % data file in the package folder (.csv, .mat); '' = spec.database
    'sample', [], ...          % [first last] quarter of the data; [] = spec.filter_range
    'presample', 4, ...        % quarters at the start of the sample that the filter reads and the likelihood leaves out;
    ...                        %   learning starts after them
    'mode', struct( ...        % search for the posterior mode
        'starts', 1, ...       % number of searches: the first from the start values, the others from prior draws
        'max_iter', 300, ...   % iterations of one search
        'tol', 1e-5, ...       % a search ends when it improves the log posterior by less than this
        'seed', 0), ...        % random numbers of the prior draws
    'sampler', struct( ...     % random-walk Metropolis-Hastings
        'draws', 0, ...        % draws per chain, the burn-in included; 0 = no sampling
        'chains', 4, ...
        'burn', 0.5, ...       % share of the draws discarded; the scale of the proposals is set within it
        'acceptance', 0.33, ...  % acceptance rate that the scale is set for
        'seed', 0));           % random numbers of the chains

% Comparisons
o.compare_with = {};

% Reporting (free-form)
o.report = struct('variables', {{}});

end
