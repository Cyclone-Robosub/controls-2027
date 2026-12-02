function results = repackSimData(results, delete_flag, path)
%{
This function loads all the .mat files found at the path, packs all the 
timeseries into the results Simulation.Output structure, deletes the
individual .mat files, and either saves the resulting Simulation.Output
structure or deletes the folder of data depending on the delete_flag.

Don't run this on a folder already containing a results structure.

%}



files = dir(fullfile(path, '*.mat'));
results_found = false;

for k = 1:length(files)
    fname = files(k).name;
    if(endsWith(fname,"results.mat"))
        results_found = true;
    end
end

if(~results_found)
    for k = 1:length(files)
        fname = files(k).name;
        data_struct_k = load(fullfile(path, fname));
        %if the type of the data structure is timeseries, stick in into results
        varName = matlab.lang.makeValidName(erase(fname, '.mat'));
        data_k = data_struct_k.(varName);
    
        if(isa(data_k,'timeseries') || istimetable(data_k))
            results.(varName) = data_k;
        elseif(isa(data_k,'struct'))
            field_names = fieldnames(data_k);
            for j = 1:length(field_names)
                extended_name = sprintf("%s_%s",varName,field_names{j});
                results.(extended_name) = data_k.(field_names{j});
            end
        end
    
        %delete the file now that it is in the results structure
        % delete(fullfile(path, fname));
    
    end
    
    if(delete_flag)
        rmdir(path);
    else
        save(fullfile(path, "results.mat"),"results",'-mat');
    end

else
    fprintf("Cannot create results.m because one was already found at the path.\nReturning the existing results instead.\n");
    results_file = load(fullfile(path,"results.mat"),"results");
    results = results_file.results;
end





end