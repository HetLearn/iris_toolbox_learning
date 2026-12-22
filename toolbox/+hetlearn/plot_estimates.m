function fig = plot_estimates(est, varargin)
%PLOT_ESTIMATES  Prior and posterior density of every estimated parameter.
%
%   fig = hetlearn.plot_estimates(est)
%   fig = hetlearn.plot_estimates(est, 'params', {'kappa', 'gain.value'}, 'file', 'fig.png', ...
%             'results_dir', folder)
%
%   Inputs
%     est   the output of hetlearn.estimate or the id of a saved estimation
%   Options
%     'params'       names, in the order of the panels (default: all)
%     'file'         also write the figure to this file (.png, .pdf)
%     'results_dir'  where a saved estimation is looked up (default <root>/results)
%
%   Output
%     fig   figure. In each panel the gray line is the prior inside the bounds, the
%           blue line the posterior (from the chains, or the normal approximation at
%           the mode), the vertical line the posterior mode
%
%   See also hetlearn.estimate, hetlearn.estimation.densities.

root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
ip = inputParser;
ip.addParameter('params', {});
ip.addParameter('file', '');
ip.addParameter('results_dir', fullfile(root, 'results'));
ip.parse(varargin{:});
if ~isstruct(est)
    L = load(fullfile(ip.Results.results_dir, char(est), 'estimation.mat'), 'est');
    est = L.est;
end
names = cellstr(ip.Results.params);
if isempty(ip.Results.params)
    names = est.params.name';
end
bad = setdiff(names, est.params.name);
if ~isempty(bad)
    error('hetlearn:plot_estimates:params', 'Not estimated: %s.', strjoin(bad, ', '));
end
n = numel(names);
nc = ceil(sqrt(n));
nr = ceil(n/nc);
fig = figure('Color', 'w', 'Position', [100 100 260*nc 190*nr]);
tl = tiledlayout(fig, nr, nc, 'TileSpacing', 'compact', 'Padding', 'compact');
for i = 1:n
    ax = nexttile(tl);
    D = est.densities(strcmp(est.densities.name, names{i}), :);
    plot(ax, D.x, D.prior, 'Color', [0.55 0.55 0.55], 'LineWidth', 1.2);
    hold(ax, 'on');
    plot(ax, D.x, D.posterior, 'Color', [0.137 0.412 0.741], 'LineWidth', 1.8);
    m = est.params.mode(strcmp(est.params.name, names{i}));
    top = max([D.prior; D.posterior], [], 'omitnan');
    plot(ax, [m m], [0 1.05*top], ':', 'Color', [0.12 0.16 0.22], 'LineWidth', 1);
    xlim(ax, [D.x(1), D.x(end)]);
    ylim(ax, [0, 1.05*top]);
    set(ax, 'YTick', [], 'Box', 'off', 'FontSize', 9);
    title(ax, strrep(names{i}, '_', '\_'), 'FontWeight', 'normal', 'FontSize', 10);
    if i == 1
        lg = legend(ax, {'prior', 'posterior', 'mode'}, 'Orientation', 'horizontal', 'Box', 'off');
        lg.Layout.Tile = 'south';
    end
end
if ~isempty(ip.Results.file)
    exportgraphics(fig, char(ip.Results.file), 'Resolution', 200);
end
end
