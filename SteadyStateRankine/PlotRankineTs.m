%% PlotRankineTs.m
% Runs RankineModel.slx (Rankine cycle with reheat) and plots the T-s
% diagram from its outputs.
%
% State points come straight from the model's outports:
%   1  CondenserState  (pump inlet, saturated liquid)
%   2  PumpedState     (boiler inlet)
%   3  BoilerState     (HP turbine inlet)
%   4  HPTurbineState  (HP turbine exit, reheater inlet)
%   5  ReheatState     (reheater exit, LP turbine inlet)
%   6  LPTurbineState  (LP turbine exit, condenser inlet)
% The lines between the states are drawn with XSteam: the boiler, reheater
% and condenser lines are constant pressure, the turbine lines are drawn
% straight (dashed), and the ideal isentropic expansions 3-4s and 5-6s are
% dotted.

ensureXSteamOnPath();

mdl = 'RankineModel';
simOut = sim(mdl);

st1 = finalBus(simOut.yout, [mdl '/CondenserState']);
st2 = finalBus(simOut.yout, [mdl '/PumpedState']);
st3 = finalBus(simOut.yout, [mdl '/BoilerState']);
st4 = finalBus(simOut.yout, [mdl '/HPTurbineState']);
st5 = finalBus(simOut.yout, [mdl '/ReheatState']);
st6 = finalBus(simOut.yout, [mdl '/LPTurbineState']);
w_HP   = finalValue(simOut.yout, [mdl '/HP Turbine Work']);
w_LP   = finalValue(simOut.yout, [mdl '/LP Turbine Work']);
q_boil = finalValue(simOut.yout, [mdl '/Specific Heat']);
q_rh   = finalValue(simOut.yout, [mdl '/Reheat Specific Heat']);
q_out  = finalValue(simOut.yout, [mdl '/Specific Heat Out']);

% Actual pump work from the enthalpy rise. The Pump's "Pump Work" outport is
% the isentropic work v*dP, not the actual work.
w_pump = st2.h - st1.h;
w_turb = w_HP + w_LP;
q_in   = q_boil + q_rh;
w_net  = w_turb - w_pump;
eta_th = w_net/q_in;
W_net  = st1.mdot*w_net/1000;       % MW

%% Print states and performance
S = [st1 st2 st3 st4 st5 st6];
stateTable = table((1:6)', [S.P]', [S.T]', [S.h]', [S.s]', [S.x]', ...
    'VariableNames', {'State','P_kPa','T_C','h_kJkg','s_kJkgK','x'});
disp(stateTable)
fprintf('HP turbine work  %8.2f kJ/kg\n', w_HP);
fprintf('LP turbine work  %8.2f kJ/kg\n', w_LP);
fprintf('Pump work        %8.2f kJ/kg\n', w_pump);
fprintf('Net work         %8.2f kJ/kg   (%.2f MW)\n', w_net, W_net);
fprintf('Heat in, boiler  %8.2f kJ/kg\n', q_boil);
fprintf('Heat in, reheat  %8.2f kJ/kg\n', q_rh);
fprintf('Heat rejected    %8.2f kJ/kg\n', q_out);
fprintf('Thermal eff.     %8.2f %%\n', 100*eta_th);
fprintf('Energy balance   %8.2e kJ/kg  (q_in - q_out - w_net)\n', q_in - q_out - w_net);

%% Process paths
pB = st2.P/100;     % boiler pressure, bar
pR = st4.P/100;     % reheat pressure, bar
pC = st1.P/100;     % condenser pressure, bar

% Saturation dome
T_sat = linspace(0.01, 373.9, 400);
sL = arrayfun(@(T) XSteam('sL_T', T), T_sat);
sV = arrayfun(@(T) XSteam('sV_T', T), T_sat);
ok = ~isnan(sL) & ~isnan(sV);
s_dome = [sL(ok), fliplr(sV(ok))];
T_dome = [T_sat(ok), fliplr(T_sat(ok))];

% 1-2 pump (pressure and enthalpy rise together)
p12 = linspace(pC, pB, 20);
h12 = linspace(st1.h, st2.h, 20);
T12 = arrayfun(@(p,h) XSteam('T_ph', p, h), p12, h12);
s12 = arrayfun(@(p,h) XSteam('s_ph', p, h), p12, h12);

% 2-3 boiler and 4-5 reheater, constant pressure
[s23, T23] = isobar(pB, st2.h, st3.h);
[s45, T45] = isobar(pR, st4.h, st5.h);

% 6-1 condenser, constant pressure
[s61, T61] = isobar(pC, st6.h, st1.h);

% 4s and 6s: ideal turbine exits
T4s = XSteam('T_ph', pR, XSteam('h_ps', pR, st3.s));
T6s = XSteam('T_ph', pC, XSteam('h_ps', pC, st5.s));

%% Plot
fig = figure('Name', 'Rankine T-s');
ax = axes(fig); hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');

turbColor = [0.85 0.45 0];
heatColor = [0.85 0 0];
plot(ax, s_dome, T_dome, 'Color', [0.5 0.5 0.5], 'LineWidth', 1.2, 'DisplayName', 'Saturation dome');
plot(ax, s12, T12, 'b', 'LineWidth', 2, 'DisplayName', '1-2 Pump');
plot(ax, s23, T23, 'Color', heatColor, 'LineWidth', 2, 'DisplayName', '2-3 Boiler');
plot(ax, [st3.s st4.s], [st3.T st4.T], '--', 'Color', turbColor, 'LineWidth', 2, 'DisplayName', '3-4 HP turbine');
plot(ax, s45, T45, 'Color', [0.75 0 0.55], 'LineWidth', 2, 'DisplayName', '4-5 Reheater');
plot(ax, [st5.s st6.s], [st5.T st6.T], '-.', 'Color', turbColor, 'LineWidth', 2, 'DisplayName', '5-6 LP turbine');
plot(ax, [st3.s st3.s], [st3.T T4s], ':', 'Color', turbColor, 'LineWidth', 1.5, 'DisplayName', 'Isentropic (3-4s, 5-6s)');
plot(ax, [st5.s st5.s], [st5.T T6s], ':', 'Color', turbColor, 'LineWidth', 1.5, 'HandleVisibility', 'off');
plot(ax, s61, T61, 'Color', [0 0.6 0.6], 'LineWidth', 2, 'DisplayName', '6-1 Condenser');

plot(ax, [S.s], [S.T], 'ko', 'MarkerFaceColor', 'k', 'HandleVisibility', 'off');
plot(ax, [st3.s st5.s], [T4s T6s], 'ko', 'HandleVisibility', 'off');
text(ax, st1.s, st1.T, '1  ', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'top');
text(ax, st2.s, st2.T, '2  ', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'bottom');
text(ax, st3.s, st3.T, '  3', 'VerticalAlignment', 'bottom');
text(ax, st4.s, st4.T, '  4', 'VerticalAlignment', 'top');
text(ax, st5.s, st5.T, '  5', 'VerticalAlignment', 'bottom');
text(ax, st6.s, st6.T, '  6', 'VerticalAlignment', 'top');
text(ax, st3.s, T4s, '4s  ', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'top');
text(ax, st5.s, T6s, '6s  ', 'HorizontalAlignment', 'right', 'VerticalAlignment', 'top');

xlabel(ax, 'Specific entropy, s [kJ/(kg K)]');
ylabel(ax, 'Temperature, T [^\circC]');
title(ax, sprintf('Reheat Rankine cycle: %g / %g / %g kPa, %g ^\\circC / %g ^\\circC', ...
    st2.P, st4.P, st1.P, st3.T, st5.T));
subtitle(ax, sprintf('\\eta_{th} = %.1f%%,  W_{net} = %.2f MW,  T_6 = %.1f ^\\circC', ...
    100*eta_th, W_net, st6.T));
legend(ax, 'Location', 'northwest');
xlim(ax, [0 9]); ylim(ax, [0 max(400, max(st3.T, st5.T) + 50)]);
hold(ax, 'off');

%% Local functions
function [s, T] = isobar(p_bar, h_start, h_end)
% Constant-pressure line between two enthalpies.
h = linspace(h_start, h_end, 300);
T = arrayfun(@(hh) XSteam('T_ph', p_bar, hh), h);
s = arrayfun(@(hh) XSteam('s_ph', p_bar, hh), h);
end

function st = finalBus(ds, blockPath)
% Final value of every element of a logged bus outport.
v = findOutport(ds, blockPath);
st = struct();
f = fieldnames(v);
for k = 1:numel(f)
    st.(f{k}) = v.(f{k}).Data(end);
end
st = orderfields(st);   % bus layouts differ between subsystems
end

function val = finalValue(ds, blockPath)
v = findOutport(ds, blockPath);
val = v.Data(end);
end

function v = findOutport(ds, blockPath)
for k = 1:ds.numElements
    e = ds{k};
    if strcmp(e.BlockPath.getBlock(1), blockPath)
        v = e.Values;
        return
    end
end
error('PlotRankineTs:noOutport', 'No logged outport "%s".', blockPath);
end

function ensureXSteamOnPath()
% XSteam is a MATLAB Add-On collection, not on the path by default.
if exist('XSteam', 'file') == 2
    return
end
addonDir = fullfile(getenv('APPDATA'), 'MathWorks', 'MATLAB Add-Ons', 'Collections', ...
    'X Steam, Thermodynamic properties of water and steam');
if isfolder(addonDir)
    addpath(addonDir);
else
    error('PlotRankineTs:noXSteam', ...
        'XSteam not found. Install the "X Steam" add-on or add it to the MATLAB path.');
end
end
