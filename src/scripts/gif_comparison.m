clc
close all
clear pool_results sim_results

% Pack the data in the pool test  folder into a single .mat file
pool_data_path = "C:\Users\kjhaydon\Documents\Robosub\26_11_23 Pool Test\rsff_yawRight";
pool_results = Simulink.SimulationOutput;
pool_results = repackSimData(pool_results, false, pool_data_path);

% Find the time where the maneuver started
start_mission_flag = pool_results.start_mission_flag.Data;
t = pool_results.start_mission_flag.Time;
start_idx = find(start_mission_flag,1);
start_t = t(start_idx)+0.28; %0.28 to cut off jump where pos resets

% Find the time where the maneuver ends
running_mission_flag = pool_results.running_mission_flag.Data;
t = pool_results.running_mission_flag.Time;
indices = find(running_mission_flag);
end_t = t(indices(end));

% Create the gif for the pool test data
make_gif = true;
make_video = false;
mannyGifTool(pool_results, pool_data_path,'test',Margin=1,...
    View='iso', MakeGif=make_gif, MakeVideo=make_video,...
    DynamicCameraMotion=true, StartTime=start_t,...
    EndTime=end_t); %valid views are iso, top, north, east, bottom

