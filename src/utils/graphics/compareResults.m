function compareResults(results_list, title_list)
results1 = results_list(1); 
results2 = results_list(2); 


%position
figure
t1 = results1.X_ctrl_Ri.Time;
t2 = results2.X_ctrl_Ri.Time;
Ri1 = squeeze(results1.X_ctrl_Ri.Data);
Ri2 = squeeze(results2.X_ctrl_Ri.Data)';
subplot(3,1,1)
plot(t1,Ri1(1,:))
hold on
plot(t2,Ri2(1,:))
title("Rix")
xlabel("Time (s)")
ylabel("Position (m)")
subplot(3,1,2)
plot(t1,Ri1(2,:))
hold on
plot(t2,Ri2(2,:))
title("Riy")
xlabel("Time (s)")
ylabel("Position (m)")
subplot(3,1,3)
plot(t1,Ri1(3,:))
hold on
plot(t2,Ri2(3,:))
title("Riz")
xlabel("Time (s)")
ylabel("Position (m)")


end