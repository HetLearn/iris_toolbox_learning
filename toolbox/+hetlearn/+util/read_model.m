function m = read_model(file, linear, A, varargin)
%READ_MODEL  Model.fromFile that reads each model file once per MATLAB session.
%
%   m = hetlearn.util.read_model(file, linear, A)
%   m = hetlearn.util.read_model(file, linear, A, 'optimal', {...})
%   m = hetlearn.util.read_model(file, linear, A, 'known', true)
%   hetlearn.util.read_model('clear')
%
%   Inputs
%     file    model file
%     linear  true/false, the 'linear' option of Model.fromFile
%     A       struct of preparser values, its 'assign' option
%   Options
%     'optimal'  the 'optimal' option of Model.fromFile (Ramsey models); {} = none
%     'known'    true: take the model read earlier in this session for the same
%                file, switches and options without looking at the file again
%                (hetlearn.load_model with 'base'); default false: the MD5 of the
%                file's text must be the one read earlier, else the file is read
%                again
%
%   Output
%     m   the parsed model: no parameter values and no solution. Its user data
%         hold hetlearn_maxlead, get(m, 'maxLead') (hetlearn.engine.solve_model).
%
%   Reading and differentiating a model file takes a few tenths of a second, a
%   solution a few milliseconds. The models are kept in memory (the last 24), and
%   assigning values to the output does not change the kept one. 'clear' forgets
%   them.
%
%   See also hetlearn.load_model, hetlearn.re_anchor_coefficients.

persistent KEPT
MAX = 24;
if isempty(KEPT)
    KEPT = struct('file', {}, 'switches', {}, 'hash', {}, 'm', {});
end
if nargin == 1 && strcmp(file, 'clear')
    KEPT = [];
    return
end
optimal = {};
known = false;
for i = 1:2:numel(varargin)
    switch varargin{i}
        case 'optimal'
            optimal = varargin{i+1};
        case 'known'
            known = logical(varargin{i+1});
        otherwise
            error('hetlearn:util:read_model', 'Unknown option ''%s''.', char(varargin{i}));
    end
end
file = char(file);
sw = sprintf('%d|%s|%s', logical(linear), hetlearn.util.struct_key(A), strjoin(cellfun(@char, ...
    cellfun(@string, optimal, 'UniformOutput', false), 'UniformOutput', false), ','));
at = find(strcmp({KEPT.file}, file) & strcmp({KEPT.switches}, sw), 1);
if known && ~isempty(at)
    m = KEPT(at).m;
    return
end
hash = hetlearn.util.md5(hetlearn.util.file_bytes(file));
if ~isempty(at) && strcmp(KEPT(at).hash, hash)
    m = KEPT(at).m;
    return
end
args = {'linear', logical(linear), 'assign', A};
if ~isempty(optimal)
    args = [args, {'optimal', optimal}];
end
m = Model.fromFile(file, args{:});
u = userdata(m);
if ~isstruct(u)
    u = struct();
end
u.hetlearn_maxlead = get(m, 'maxLead');
m = userdata(m, u);
KEPT(at) = [];
KEPT(end+1) = struct('file', file, 'switches', sw, 'hash', hash, 'm', m);
if numel(KEPT) > MAX
    KEPT(1) = [];
end
end
