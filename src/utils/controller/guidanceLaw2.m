function [qib_int_u, Rb_error, action_id_out, idle_wp_out, Rb_u, integrator_reset, debug] = guidanceLaw2(X, X_u, Ri_e_tol, Eul_e_tol, cmd, new_cmd_flag, t, overwrite_state_error_flag, Rb_error_inject, overwrite_state_setpoint_flag, Rb_sp_inject)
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
    new_cmd_flag - flag if the commandExecuter received a new command to
    open back up the latch

Outputs:
    qib_int_u - the intermediate quaternion waypoint for quat pids
    Rb_error - the position error for position pids
    action_id_out - ID of whether Manny is turning, driving, or settling,
    or bypassing the guidance law
    driving
    idle_wp_out - the idle waypoint for the upstream command executor, if 
    one is required
    Rb_u - the current position waypoint in the body frame
    Rb_error - the current position error
    debug - a variable for debugging that can be assigned to whatever is
    convenient

Note on idle_wp:
Idle waypoints are used when the cmd.wp_mask contains zeros for some of the
mask fields. This means the user does not care what these values are set
to, so we should set them to something sensible. For position, we should
use the current position and set a latch so the waypoint is not re-defined
if we drift. For pitch and roll, always use zero. For yaw, start with our
current yaw, but overwrite it if we need to drive to a far away waypoint
with the yaw required to point there. 
%}
debug = cmd.cmd_id;

% Action IDs
TURNING = 0;
DRIVING = 1;
SETTLING = 2;
BYPASS = 3;

% Persistent Vars
persistent idle_wp_latch idle_wp action_id turning_wp_latch turning_wp_Ri...
     turning_timer_timeout

%todo - move this to tuning
turning_hold = 1;

if(isempty(idle_wp_latch))
    idle_wp_latch = false;
end
if(isempty(idle_wp))
    idle_wp = zeros(6,1);
    idle_wp(1:3) = X.Ri;
    idle_wp(4:6) = [0;0;X.Eul(3)]; %no pitch and roll, current yaw
end
if(isempty(action_id))
    action_id = BYPASS;
end
if(isempty(turning_wp_latch))
    turning_wp_latch = false; 
end
if(isempty(turning_wp_Ri))
    turning_wp_Ri = X.Ri;
end
if(isempty(turning_timer_timeout))
    turning_timer_timeout = 0;
end

%if this is a new cmd, open back up the idle_wp_latch
if(new_cmd_flag)
    idle_wp_latch = false;
    turning_wp_latch = false; % Prevent holding old turn position on new cmd
    idle_wp(4:6) = [0; 0; X.Eul(3)];
    integrator_reset = true;
else
    integrator_reset = false;
end

if(any(~cmd.wp_mask(1:3)))
    if(~idle_wp_latch)
        idle_wp(1:3) = X.Ri;
        idle_wp_latch = true;
    end
    X_u.Ri = cmd.wp(1:3).*cmd.wp_mask(1:3) + idle_wp(1:3).*~cmd.wp_mask(1:3);
    X_u.Rb = X.Cbi * X_u.Ri;
end

if(any(~cmd.wp_mask(4:6)))
    Eul_u_final = cmd.wp(4:6).*cmd.wp_mask(4:6) + idle_wp(4:6).*~cmd.wp_mask(4:6);
    X_u.qib = eulToQuat(Eul_u_final);
end


% Default return values for certain commands
if(~isequal(char(cmd.cmd_id),'drv_to_world_wp_'))
    qib_int_u = X_u.qib;
    Rb_u = X_u.Rb;
    Rb_error = X_u.Rb - X.Rb;
    idle_wp_out = idle_wp;
    action_id_out = BYPASS;
    turning_wp_latch = false; 
    return
end

if(overwrite_state_setpoint_flag) %quat overwrite is done elsewhere
    qib_int_u = X_u.qib;
    Rb_u = Rb_sp_inject;
    Rb_error = Rb_u - X.Rb;
    idle_wp_out = idle_wp;
    action_id_out = BYPASS;
    turning_wp_latch = false; 
    return
end
if(overwrite_state_error_flag) %quat error overwrite is done elsewhere
    qib_int_u = X_u.qib;
    Rb_error = Rb_error_inject;
    Rb_u = Rb_error + X.Rb; %back calculate what Rb_u would be for this error
    idle_wp_out = idle_wp;
    action_id_out = BYPASS;
    turning_wp_latch = false; 
    return
end

%calculate the yaw error between the current heading and a vector to the wp
Ri_error = X_u.Ri - X.Ri;
yaw_u = atan2(Ri_error(2), Ri_error(1));
yaw_error = atan2(sin(yaw_u - X.Eul(3)), cos(yaw_u - X.Eul(3)));

%if we are very close the waypoint in 2D, just use the X_u setpoints and latch
%the idle waypoint so it doesn't flop around as we get super close
if(hypot(Ri_error(1), Ri_error(2)) <= Ri_e_tol)
    qib_int_u = X_u.qib;
    Rb_u = X_u.Rb;
    Rb_error = X_u.Rb - X.Rb;
    idle_wp_out = idle_wp;
    action_id_out = SETTLING;
    % turning_wp_latch = false; 
    return
end
%if we are far from the waypoint and not facing it, correct yaw first
if((abs(yaw_error) > Eul_e_tol) || t < turning_timer_timeout)
    Eul_u = [0;0;yaw_u];
    qib_int_u = eulToQuat(Eul_u);
    %create a turning wp to station keep, if we don't already have one
    if(~turning_wp_latch)
        turning_wp_Ri = X.Ri;
        turning_wp_latch = true;
        idle_wp(6) = yaw_u; %let this number be overwritten without touching idle_wp_latch
        integrator_reset = true;
        turning_timer_timeout = t + turning_hold; 
    end
    %if we bounced back after we already started the timer, reset it
    if((abs(yaw_error) > Eul_e_tol) && t < turning_timer_timeout)
        turning_timer_timeout = t + turning_hold;
    end
    Rb_u = X.Cbi*turning_wp_Ri; %calculate body frame wp from turning wp
    Rb_error = Rb_u - X.Rb;
    idle_wp_out = idle_wp;
    action_id_out = TURNING;
    return
end
%if the code has not returned yet, we are facing the waypoint but far
Eul_u = [0;0;yaw_u];
qib_int_u = eulToQuat(Eul_u);
Rb_u = X_u.Rb;
Rb_error = Rb_u - X.Rb;
idle_wp_out = idle_wp;
action_id_out = DRIVING;
turning_wp_latch = false; 


end