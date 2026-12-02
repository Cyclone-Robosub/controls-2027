function [qib_int_u, Rb_error, action_id_out, idle_wp, Rb_u, debug] = guidanceLaw(X, X_u, Ri_e_tol, Eul_e_tol, cmd, overwrite_state_error_flag, Rb_error_inject, overwrite_state_setpoint_flag, Rb_sp_inject)
%{
This function's purpose is to break up turning and driving operations for
certain command types to give Manny two behaviors that are consistent for
all drive-to-waypoint type commands. 
1. If the waypoint is far away, turn to face the waypoint first, then drive
straight towards it. Once near the waypoint, settle to the commanded
heading.
2. If attitude error grows too large, stop driving and correct the attitude
before proceeding. 

Inputs:
    X - the current robot state in X_bus format
    X_u - the desired robot state in X_bus format
    Ri_e_tol - the tolerance used to determine if an intermediate heading
    is necessary.
    Eul_e_tol - the tolerance used to determine if the heading is good
    enough to drive
    cmd - the command in cmd_bus format, used to only let the guidance law
    act in certain modes
    overwrite_state_error_flag - flag used for injecting state errors
    Rb_error_inject - the inject for position error in the body frame
    overwrite_state_setpoint_flag - flag used for injection state setpoints
    Rb_sp_inject - the inject for position setpoint in the body frame

Outputs:
    qib_int_u - the intermediate quaternion waypoint for quat pids
    Rb_error - the position error for position pids
    action_id_out - ID of whether Manny is turning, driving, or settling,
    or bypassing the guidance law
    driving
    idle_wp - the idle waypoint for the upstream command executor, if one
    is required
    Rb_u - the current position waypoint in the body frame
    Rb_error - the current position error
    debug - a variable for debugging that can be assigned to whatever is
    convenient

%}
debug = 0;

persistent persistant_yaw_target
persistent action_id
persistent prior_action_id
persistent new_waypoint_latch %true for the single step when a new waypoint is received
persistent prior_Ri_u %used to update latch

if(isempty(action_id))
    action_id = 1;
end
if(isempty(prior_action_id))
    prior_action_id = action_id;
end
if(isempty(new_waypoint_latch))
    new_waypoint_latch = false;
end
if(isempty(prior_Ri_u))
    prior_Ri_u = [999;999;999];
end
if(isempty(persistant_yaw_target))
    persistant_yaw_target = 0;
end



%unpack the required inputs (wb_u and dRi_u are assumed zero)
Ri = X.Ri;
Ri_u = X_u.Ri;
qib = X.qib; %[vector, scalar]
qib_u = X_u.qib;


if(~isequal(prior_Ri_u, Ri_u))
    new_waypoint_latch = true;
    prior_Ri_u = Ri_u;
else
    new_waypoint_latch = false;
    prior_Ri_u = Ri_u;
end

%project the position target and position onto the xy inertial plane
Ri_xy_u = [Ri_u(1); Ri_u(2)];
Ri_xy = [Ri(1); Ri(2)]; 
%find the error vector from the vehicle to the target
Ri_xy_e = Ri_xy_u - Ri_xy; 
pitch_u = 0; %to keep vehicle level 
roll_u = 0;
yaw_u = atan2(Ri_xy_e(2),Ri_xy_e(1)); %pi

if(new_waypoint_latch)
    %find the yaw to point at the target
    persistant_yaw_target = yaw_u;

elseif(action_id ~= prior_action_id)
    %update the yaw target every time the action id changes
    persistant_yaw_target = yaw_u;
end




%TODO - add some filtering to prevent jitter from yaw_u recalc
%TODO - remove unused persistent_yaw_target code
%if the position error is large, use yaw target for the target quaternion
if(norm(Ri_xy_e) >= Ri_e_tol)
    qib_int_u = eulToQuat([roll_u, pitch_u, persistant_yaw_target]);
    % persistant_yaw_target = yaw_u;
else
    % persistant_yaw_target = yaw_u;
    qib_int_u = qib_u;
end

%calculate the quaternion error between the current and target attitudes
qib_e = quatError(qib, qib_int_u); %expected in the form [vector; scalar]

%calculate the roll, pitch, and yaw error from this quaternion
Eul_e = quatToEul(qib_e);

%If the trick ID is duration trick, no need to make any intermediate yaw
%waypoints so just use the qib_u
if(isequal(char(cmd.cmd_id),'distance_trick__') || isequal(char(cmd.cmd_id),'drv_to_world_wp_'))
    if(isequal(char(cmd.trick_id), 'barrel_roll_____'))
        Eul_e = [0; Eul_e(2); Eul_e(3)];
    end
end

%if any of the angle errors are large, don't command forward or up
if(max(abs(Eul_e)) > Eul_e_tol) %TURNING
    %allow for x, y, and z body commands (these should be small due to the
    %idle waypoint)
    Cib = quatToRotm(qib);
    Cbi = Cib';
    Ri_u = [Ri(1);Ri(2);Ri_u(3)]; %only use z-error while turning
    Rb_u = Cbi*Ri_u;
    Rb = Cbi*Ri;
    Rb_error = Rb_u - Rb;
    Rb_error = [0;0;Rb_error(3)]; %overwrite (comment out if you want to allow full position control during rotation)
    action_id = 1;
    

elseif(norm(Ri_xy_e) >= Ri_e_tol) %DRIVING
    %use only forward and up commands if we are far away the target
    %this will only be reached if the vehicle is level and pointing toward
    %the target, so no need to convert any of these to the body frame.
    %once we reach driving mode, clear the persistant yaw target
    Cib = quatToRotm(qib);
    Cbi = Cib';
    Rb_u = Cbi*Ri_u;
    Rb = Cbi*Ri;
    Rb_error = Rb_u - Rb;
    % Rb_error = [norm(Ri_xy_e); 0; Ri_u(3) - Ri(3)]; %test this more
    action_id = 2;
    

else %SETTLING
    %allow for x, y, and z body commands
    Cib = quatToRotm(qib);
    Cbi = Cib';
    Rb_u = Cbi*Ri_u;
    Rb = Cbi*Ri;
    Rb_error = Rb_u - Rb;
    action_id = 3;
    
end

%allow sliding for specific cases
if((cmd.cmd_id)==int8('duration_trick__'))
    Cib = quatToRotm(qib);
    Cbi = Cib';
    Rb_u = Cbi*Ri_u;
    Rb = Cbi*Ri;
    Rb_error = Rb_u - Rb;
    qib_int_u = qib_u;
    persistant_yaw_target = X_u.Eul(3);
    action_id = 4;
end

if(overwrite_state_setpoint_flag)
    Rb_u = Rb_sp_inject;
    Rb = Cbi*Ri;
    Rb_error = Rb_u - Rb;
end

if(overwrite_state_error_flag)
    Rb_error = Rb_error_inject;
end


action_id_out = action_id;
driving_yaw_target = persistant_yaw_target;
prior_action_id = action_id;

debug = cmd.cmd_id;
end