function c = model_code(b)
%MODEL_CODE  The lines of a model file without comments, to compare generated files with a reference.
%
%   c = model_code(b)
%
%   Input
%     b  the file's bytes (hetlearn.util.file_bytes) or its text
%
%   Output
%     c  cellstr of the lines, trimmed; empty lines and lines that start with % are dropped, so
%        an edited header comment or another line ending does not count as a change of the model

c = strtrim(strsplit(strrep(reshape(char(b), 1, []), sprintf('\r'), ''), newline));
c = c(~cellfun(@isempty, c) & ~startsWith(c, '%'));
end
