%% Rankine Cycle Parameters

P_boiler = 8000;     % kPa
P_cond = 10;         % kPa
T_boiler = 480;      % Celsius

eta_turbine = 0.85;
eta_pump = 0.80;

mdot = 5;            % kg/s


%% Partial T-s diagram for Rankine cycle
% Assumes XSteam is on the MATLAB path

clearvars -except P1_ws T1_ws h1_ws s1_ws P2_ws T2_ws h2_ws s2_ws P3_ws T3_ws h3_ws s3_ws

P1 = 10;       T1 = 45.81;   h1 = 191.81;   s1 = 0.6492;
P2 = 8000;     T2 = 46.5;    h2 = 201.9;    s2 = 0.656;
P3 = 8000;     T3 = 480;     h3 = 3350;     s3 = 6.66;




%% Extract final values from To Workspace arrays
% If your variables are just scalars, this still works if you replace with the scalar directly.


%% Saturation dome
T_sat = linspace(1, 373.9, 500);   % degC, up to near critical point

sL = zeros(size(T_sat));
sV = zeros(size(T_sat));

for i = 1:length(T_sat)
    sL(i) = XSteam('sL_T', T_sat(i));
    sV(i) = XSteam('sV_T', T_sat(i));
end

%% Build pump path (simple straight interpolation in state space)
% This is just for visualization right now.
Np = 30;
s_pump = linspace(s1, s2, Np);
T_pump = linspace(T1, T2, Np);

%% Build boiler path at constant pressure using enthalpy sweep
Nb = 200;
h_boiler = linspace(h2, h3, Nb);

T_boiler = zeros(size(h_boiler));
s_boiler = zeros(size(h_boiler));

Pboiler_bar = P2/100;   % XSteam wants bar

for i = 1:length(h_boiler)
    T_boiler(i) = XSteam('T_ph', Pboiler_bar, h_boiler(i));
    s_boiler(i) = XSteam('s_ph', Pboiler_bar, h_boiler(i));
end

%% Plot
figure
hold on
grid on
box on

% Saturation dome
plot(sL, T_sat, 'g', 'LineWidth', 1.5)
plot(sV, T_sat, 'g', 'LineWidth', 1.5)

% Pump path
plot(s_pump, T_pump, 'b', 'LineWidth', 2)

% Boiler path
plot(s_boiler, T_boiler, 'r', 'LineWidth', 2)

% State points
plot([s1 s2 s3], [T1 T2 T3], 'ko', 'MarkerFaceColor', 'k')

% Labels
text(s1, T1, ' 1')
text(s2, T2, ' 2')
text(s3, T3, ' 3')

xlabel('Specific Entropy, s [kJ/kg-K]')
ylabel('Temperature, T [^\circC]')
title('Partial Rankine Cycle T-s Diagram (States 1-2-3)')

legend('Sat. liquid line','Sat. vapour line','Pump','Boiler','States', ...
    'Location','best')

hold off