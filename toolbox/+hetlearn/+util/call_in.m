function out = call_in(folder, fcn, varargin)
%CALL_IN  Call a function file of a model package from the package folder.
%
%   out = hetlearn.util.call_in(folder, fcn, ...)
%
%   Inputs
%     folder  model package folder (spec.folder)
%     fcn     name of a function file in that folder (spec.params,
%             spec.sstate); the other inputs are passed on to it
%
%   The call is made with folder as the current folder, which MATLAB searches
%   before the path, so a file of the same name in another package is never used.

old = cd(folder);
back = onCleanup(@() cd(old));
clear(char(fcn));                  % drop a copy loaded from another folder
out = feval(char(fcn), varargin{:});
end
