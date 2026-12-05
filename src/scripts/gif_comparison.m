clc
close all
clear pool_results sim_results

%refreshes the file path in case clear all was called
if(~exist('prj_path_list','var')) 
    prj_path_list = getProjectPaths();
end

%% Import Data
% Pack the data in the pool test  folder into a single .mat file
name = "rsff_yawRight";
pool_data_path = "C:\Users\kjhaydon\Documents\Robosub\26_11_23 Pool Test\" + name + "\results.mat";
pool_results = load(pool_data_path);
pool_results = pool_results.results;

%slice out the part where the mission is running
running_mission_flag = squeeze(pool_results.running_mission_flag.Data);
t = pool_results.running_mission_flag.Time;
indices = find(running_mission_flag);
t_start = t(indices(1)) + 0.25;
t_end = t(indices(end));
pool_results = sliceMission(pool_results, t_start, t_end);
pwm_input = pool_results.pwm_ctrl;

%% Sim
% Bus Setup
run('setup_cmd_bus.m');
run('setup_state_bus.m');
run('setup_sensor_bus.m');
run('setup_imu_bus.m');
run('setup_dvl_bus.m');
run('setup_joystick_bus.m');

%Parameters
% P = loadParameters();
P = createParameters();
% saveParameters(P);

%Tuning
% T = loadTuning();
T = createTuning();
% saveTuning(T);

%Initial Conditions
% I = loadInits();
I = createInits();
% saveInits(I);

%Simulink Settings
% S = loadSim();
S = createSim();
% saveSim(S);

%buses that depend on settings
run('setup_FF_maneuvers_bus.m');
run('setup_RSFF_maneuvers_bus.m');

%{
Note, if you receive an error from the ROS blocks saying something about a
different model that is not the one you have selected not being loaded this
is a limitation from using ros blocks in subsystem references. The fix for
this is running`bdclose('all')` then resetting your model.
%}

%overrides for common settings
S.tspan = pwm_input.Time(end);

model_name = "Playback_SIM";

%if true, data is deleted from file system but saved in the workspace for post processing
delete_data_flag = true; 
prj_path_list.prior_run_path = configureToFileBlocks(model_name, prj_path_list.data_path); 

%setup the sim
simIn = Simulink.SimulationInput(model_name);
simIn = setExternalInput(simIn, pwm_input);
fprintf("Running the sim.\n")
sim_results = sim(simIn);

%repackage all the data into a single results obj, flattening structures
sim_results = repackSimData(sim_results, delete_data_flag, prj_path_list.prior_run_path);

fprintf("Done.\n");

%% Comparison
compareResults([sim_results, pool_results], ["Sim", "Pool Test"]);