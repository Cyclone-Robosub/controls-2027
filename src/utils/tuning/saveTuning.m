function saveTuning(T, name)
%{
Saves the tuning structure T from createTuning to a file with the file name
T_<name>.txt. If a file with that name is already found, it is overwritten.
%}

if(~exist('prj_path_list','var')) 
    prj_path_list = getProjectPaths();
end

fname = fullfile(prj_path_list.inits_path, "tunings", "T_" + string(name) + ".txt");

%delete the file if it already exists
if(isfile(fname))
    delete(fname);
end

%create the new file
fid = fopen(fname,'w');
fprintf(fid,'%s\n',"Tuning, " + name);

%add timestamp
time_str = string(datetime('now','Format','uuuu_MM_dd_HH_mm_ss'));
fprintf(fid,'%s\n',"Date Updated, " + time_str);

field_names = fields(T);
for k = 1:numel(field_names)
    if(isa(T.(field_names{k}),'struct')) 
        main_struct = T.(field_names{k});
        sub_field_names = fieldnames(main_struct);
        for j = 1:numel(sub_field_names)
            extended_name = sprintf("%s, %s",field_names{k},sub_field_names{j});
            fprintf(fid, '%s\n', string(extended_name) + ", " + string(main_struct.(sub_field_names{j})));
        end
    else
        fprintf(fid, '%s\n', string(field_names{k}) + ", " + string(T.(field_names{k})));
    end
end

fclose(fid);

end