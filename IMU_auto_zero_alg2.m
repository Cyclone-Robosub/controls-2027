a_u = [0;0;-9.8];
sensor_read = zeros(3,1);
guess = zeros([3,1,2]);
guess(:,:,1) = [0*pi/180;0*pi/180;0*pi/180];
for i = 1:3
    sensor_read(i) = mean(results.sensors_imu_lin_acc.Data(i,:,:));
end

%initial guess
Eul_est = [1.4;0;0];

opts = optimoptions('fsolve', 'Algorithm', 'levenberg-marquardt', ...
    'Display', 'off', 'FunctionTolerance', 1e-12);

% fixed yaw
residual_fcn = @(roll_pitch) eulToRotm([roll_pitch(1); roll_pitch(2); Eul_est(3)]) * sensor_read - a_u;
roll_pitch_est = fsolve(residual_fcn, Eul_est(1:2), opts);

Eul_est = [roll_pitch_est(1); roll_pitch_est(2); Eul_est(3)]
Cbimu_est = eulToRotm(Eul_est);

Cbimu_est*sensor_read

Cbimu_est