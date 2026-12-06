function rosmsgOut = DebugState(slBusIn, rosmsgOut)
%#codegen
%   Copyright 2021 The MathWorks, Inc.
    rosmsgOut.position = bus_conv_fcns.ros2.busToMsg.geometry_msgs.Vector3(slBusIn.position,rosmsgOut.position(1));
    rosmsgOut.orientation = bus_conv_fcns.ros2.busToMsg.geometry_msgs.Vector3(slBusIn.orientation,rosmsgOut.orientation(1));
    rosmsgOut.velocity = bus_conv_fcns.ros2.busToMsg.geometry_msgs.Vector3(slBusIn.velocity,rosmsgOut.velocity(1));
    rosmsgOut.angular_velocity = bus_conv_fcns.ros2.busToMsg.geometry_msgs.Vector3(slBusIn.angular_velocity,rosmsgOut.angular_velocity(1));
end
