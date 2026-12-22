function save_mat(file, s)
%SAVE_MAT  Write the fields of a struct as the variables of a MAT file, in one piece.
%
%   hetlearn.util.save_mat(file, s)
%
%   The file is written under another name and then renamed, so an interruption never
%   leaves half a file. When another program holds the file for a moment, as the
%   client of a synchronized folder does, writing is tried again for half a minute.

tmp = [file '.tmp'];
for k = 1:60
    try
        save(tmp, '-struct', 's', '-mat');
        [ok, why] = movefile(tmp, file, 'f');
    catch err
        ok = false;
        why = err.message;
    end
    if ok
        return
    end
    pause(0.5);
end
error('hetlearn:util:save_mat', 'Cannot write %s: %s', file, why);
end
