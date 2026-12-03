function results_out = sliceMission(results_in, t_start, t_end)

results_out = Simulink.SimulationOutput;
names = results_in.who;

for k = 1:numel(names)
    el = results_in.(names{k});
    t = squeeze(el.Time);
    data = squeeze(el.Data);
    [n,m,w] = size(data);

    if(n < m)
        data = data';
    end
    
    if(w == 1) %handle vectors and matrices separately
        %find the slice indices
        [~, idx_start] = min(abs(t - t_start));
        [~, idx_end] = min(abs(t - t_end));
        data = data(idx_start:idx_end,:);
        t = t(idx_start:idx_end);
        t = t - t(1);
        
        %repack
        new_el = timeseries(data,t);
        results_out.(names{k}) = new_el;
    end
end

end