function [X_u, cmd_status,hold_timer_out,cmd_hold_time, debug] = commandExecuter2(t, cmd, X, action_id, idle_wp ,new_cmd_reset)
%{
This function handles a single command at a time from discountExecutive.

TBA
%}
debug = 0;

%unpack current states from X (type X_bus)
Eul = X.Eul;
yaw = Eul(3);
Ri = X.Ri;



%initialize the persistent variables
persistent hold_timer_start_time
persistent cmd_specific_wp
persistent prior_action_id

%initial states for persistent variables
if isempty(hold_timer_start_time)
    hold_timer_start_time = t;
end
if isempty(cmd_specific_wp)
    cmd_specific_wp = idle_wp;
end
if isempty(prior_action_id)
    prior_action_id = 0;
end

%pass to next timestep
prior_action_id = action_id;

%Reset the persistent variables used to execute commands if new_cmd_reset
if(new_cmd_reset)
    hold_timer_start_time = t;
    prior_action_id = 0;
    fprintf("New command reset received!");
    char(cmd.cmd_id)
    char(cmd.trick_id)
end


%% Switch Command Types
switch char(cmd.cmd_id) %case must match exactly with importMission.m
    case 'drv_to_world_wp_' 
        %drive between waypoints defined in the inertial frame
        [cmd_status, hold_timer, X_u, hold_timer_start_time] = ...
            executeDriveToWorldWaypoint(cmd, idle_wp, X,...
            hold_timer_start_time, t);

        %cmd_specific_wp is unused for this maneuver, so just make it idle
        cmd_specific_wp = idle_wp;

    case 'duration_trick__'
        %do a trick that lasts for a specific duration
        [cmd_status, hold_timer, X_u, hold_timer_start_time, cmd_specific_wp] = ...
            executeDurationTrick(cmd, idle_wp, X, hold_timer_start_time,...
            t, new_cmd_reset, cmd_specific_wp);
    case 'distance_trick__'
        %create a body relative waypoint and drive there using the
        %specified trick
        [cmd_status, hold_timer, X_u, hold_timer_start_time, cmd_specific_wp, debug] = ...
            executeDistanceTrick(cmd, idle_wp, X, hold_timer_start_time,...
            t, new_cmd_reset, cmd_specific_wp);
        
    case 'idle____________'
        %if we are not in a known command or are idle, just use idle_wp
        %pack up state bus
        X_u.Ri = idle_wp(1:3);
        X_u.Rb = X.Cbi*idle_wp(1:3); %target waypoint in body frame at CURRENT attitude
        X_u.Eul = idle_wp(4:6);
        X_u.qib = eulToQuat(idle_wp(4:6));
        X_u.Cib = eulToRotm(idle_wp(4:6));
        X_u.Cbi = X_u.Cib';
        X_u.dRi = zeros(3,1);
        X_u.dRb = zeros(3,1);
        X_u.wb = zeros(3,1);
        X_u.wi = zeros(3,1);
        X_u.ddRi = zeros(3,1);
        X_u.ddRb = zeros(3,1);
        X_u.alt = 0; %TODO (fix this if used in fb control ever)

        hold_timer_start_time = t; 
        hold_timer = 0;
        cmd_status = int8('RUNN');
    otherwise
        %if we are not in a known command or are idle, just use idle_wp
        X_u.Ri = idle_wp(1:3);
        X_u.Rb = X.Cbi*idle_wp(1:3); %target waypoint in body frame at CURRENT attitude
        X_u.Eul = idle_wp(4:6);
        X_u.qib = eulToQuat(idle_wp(4:6));
        X_u.Cib = eulToRotm(idle_wp(4:6));
        X_u.Cbi = X_u.Cib';
        X_u.dRi = zeros(3,1);
        X_u.dRb = zeros(3,1);
        X_u.wb = zeros(3,1);
        X_u.wi = zeros(3,1);
        X_u.ddRi = zeros(3,1);
        X_u.ddRb = zeros(3,1);
        X_u.alt = 0; %TODO (fix this if used in fb control ever)

        hold_timer_start_time = t; 
        hold_timer = 0;
        cmd_status = int8('RUNN');

end %switch

if(isequal(cmd_status,int8('FAIL')))
    char(cmd.cmd_id)
    char(cmd.trick_id)
end

%configure outputs for debugging
hold_timer_out = hold_timer;
cmd_hold_time = cmd.hold_time;

%maintain shape of cmd_status
cmd_status = cmd_status(:);

end %executeCommand
