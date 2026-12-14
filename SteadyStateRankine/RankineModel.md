# RankineModel.slx

Steady-state Rankine cycle with **single reheat**, a non-ideal pump and non-ideal
HP and LP turbines. Last updated 2026-12-14.

**Status: complete closed cycle (1 → 2 → 3 → 4 → 5 → 6 → 1). Compiles and
simulates with no unconnected ports or lines.** Run `PlotRankineTs` to simulate
and draw the T-s diagram.

| State | Where | Description |
|---|---|---|
| 1 | `CondenserState` | Saturated liquid at condenser pressure (pump inlet) |
| 2 | `PumpedState` | Compressed liquid at boiler pressure (boiler inlet) |
| 3 | `BoilerState` | Superheated steam at boiler pressure, T_boiler (HP turbine inlet) |
| 4 | `HPTurbineState` | HP turbine exit at reheat pressure (reheater inlet) |
| 5 | `ReheatState` | Reheated steam at reheat pressure, T_reheat (LP turbine inlet) |
| 6 | `LPTurbineState` | LP turbine exit at condenser pressure (condenser inlet) |

## How to run

```matlab
PlotRankineTs      % simulates RankineModel, prints the state table, plots T-s
```

`PlotRankineTs` adds XSteam to the path if it is missing. If you run `sim` on the
model directly, XSteam must already be on the path. It is installed as a MATLAB
Add-On collection, which is not on the path by default.

## Units

| Quantity | Unit |
|---|---|
| Pressure `P` | kPa (converted to bar inside the MATLAB Functions for XSteam) |
| Temperature `T` | °C |
| Enthalpy `h` | kJ/kg |
| Entropy `s` | kJ/(kg·K) |
| Specific volume `v` | m³/kg |
| Mass flow `mdot` | kg/s |
| Quality `x` | – (`NaN` outside the dome) |
| Rates | kW |

Properties come from **XSteam** (IAPWS IF-97), called with `coder.extrinsic`.

## Top level

The diagram follows the order of a reheat Rankine schematic. The top row runs
left to right: **Boiler → HP Turbine → Reheater → LP Turbine**. The LP turbine
exhaust drops down the right side to the **Condenser**, and the bottom row runs
right to left back to the **Pump**, which feeds up the left side into the Boiler.
The Pump and Condenser blocks are mirrored so the bottom row flows right to
left. The six loop lines are labelled `State 1`–`State 6`.

`P_cond` (Turbine outlet pressure and Condenser) and `eta_turbine` (both
turbines) are shared through `[P_cond]` and `[eta_turbine]` Goto/From tags. Their
Constant blocks sit at the bottom right. The four commented-out MATLAB Function
blocks along the bottom (`state_P_sat_liquid`, `state_P_T`, `state_P_h`,
`state_P_s`) are not part of the cycle.

```mermaid
flowchart LR
    BOIL["Boiler"] -- "State 3" --> HP["HP Turbine"]
    HP -- "State 4" --> RH["Reheater"]
    RH -- "State 5" --> LP["LP Turbine"]
    LP -- "State 6" --> COND["Condenser"]
    COND -- "State 1" --> PUMP["Pump"]
    PUMP -- "State 2" --> BOIL
    TB["T_boiler = 480"] --> BOIL
    PR["P_reheat = 700"] --> HP
    TR["T_reheat = 440"] --> RH
    ET["eta_turbine = 0.85<br/>(Goto/From)"] -.-> HP
    ET -.-> LP
    PC["P_cond = 10<br/>(Goto/From)"] -.-> LP
    PC -.-> COND
    MD["mdot = 5"] --> COND
    PB["P_boiler = 8000"] --> PUMP
    EP["eta_pump = 0.8"] --> PUMP
```

The loop closes visually, but Simulink sees **no algebraic loop**. State 1 is
saturated liquid, so it depends only on the condenser pressure constant (and
`mdot` on its constant), not on the LP turbine exit state. The LP turbine exit
state feeds only the condenser's heat-rejection calculation.

### Inputs (Constant blocks)

| Block | Value | Meaning | Feeds |
|---|---|---|---|
| P_boiler | `8000` | Boiler pressure, kPa | Pump `Boiler P` |
| T_boiler | `480` | Boiler exit temperature, °C | Boiler `TempBoiler` |
| P_reheat | `700` | Reheat pressure, kPa | HP Turbine `Outlet P` |
| T_reheat | `440` | Reheat exit temperature, °C | Reheater `TempReheat` |
| P_cond | `10` | Condenser pressure, kPa | Goto `[P_cond]` → LP Turbine `Outlet P`, Condenser `Condenser P` |
| eta_turbine | `0.85` | Turbine isentropic efficiency (both turbines) | Goto `[eta_turbine]` → HP and LP Turbine `Efficiency` |
| eta_pump | `0.8` | Pump isentropic efficiency | Pump `Efficiency` |
| mdot | `5` | Mass flow, kg/s | Condenser `mdot` |

### Outports (logged to `yout`)

| # | Outport | Source | Unit |
|---|---|---|---|
| 1 | BoilerState | Boiler | bus (state 3) |
| 2 | Specific Heat | Boiler, `q_boil = h₃ − h₂` | kJ/kg |
| 3 | Heat input rate | Boiler, `mdot · q_boil` | kW |
| 4 | Pump Work | Pump, isentropic `v₁ · ΔP` (see known issues) | kJ/kg |
| 5 | PumpedState | Pump | bus (state 2) |
| 6 | HPTurbineState | HP Turbine | bus (state 4) |
| 7 | CondenserState | Condenser | bus (state 1) |
| 8 | HP Turbine Work | HP Turbine, `h₃ − h₄` | kJ/kg |
| 9 | Specific Heat Out | Condenser, `q_out = h₆ − h₁` | kJ/kg |
| 10 | Heat rejection rate | Condenser, `mdot · q_out` | kW |
| 11 | ReheatState | Reheater | bus (state 5) |
| 12 | Reheat Specific Heat | Reheater, `q_rh = h₅ − h₄` | kJ/kg |
| 13 | Reheat heat input rate | Reheater, `mdot · q_rh` | kW |
| 14 | LPTurbineState | LP Turbine | bus (state 6) |
| 15 | LP Turbine Work | LP Turbine, `h₅ − h₆` | kJ/kg |

## Subsystems

The HP and LP Turbines are identical copies of one Turbine subsystem, and the
Reheater is a copy of the Boiler. Only the inputs they're wired to differ.

### Condenser (state 6 → state 1)

Inputs: `TurbineState` (← LP Turbine), `Condenser P`, `mdot`.
Outputs: `CondenserState`, `Specific Heat Out`, `Heat rejection rate`.

1. **saturated_liquid(P)** (MATLAB Function) returns `T = Tsat`, `h = h_f`,
   `s = s_f`, `v = v_f`, `x = 0` at `P`.
2. **Bus Creator** builds `CondenserState = {P, h, T, s, v, x, mdot}`, with `mdot` from
   the `mdot` inport.
3. **Bus Selector** pulls `h` (h₆) and `mdot` from the incoming turbine state.
4. **Sum** (`+−`) gives `q_out = h₆ − h₁`. **Product** gives `Q̇_out = mdot · q_out`.

### Pump (state 1 → state 2)

Inputs: `State` (← `CondenserState`), `Boiler P`, `Efficiency`.
Outputs: `PumpedState`, `Work`.

1. **Bus Selector** pulls `P`, `h`, `v`, `mdot` from `State`.
2. **Sum** (`−+`) gives `ΔP = Boiler P − P`.
3. **Product** gives `w_s = v · ΔP`, the isentropic work.
4. **Divide** gives `w_s / η_p`, the actual work.
5. **Sum1** gives `h₂ = h₁ + w_s / η_p`.
6. **state_P_h(P, h)** (MATLAB Function) returns `T, s, v, x` at `(Boiler P, h₂)`.
7. **Bus Creator** builds `PumpedState = {P, h, T, s, v, x, mdot}`.
8. `Work` outport = `w_s` (isentropic).

### Boiler (state 2 → state 3) and Reheater (state 4 → state 5)

Boiler inputs: `PumpOutState`, `TempBoiler`. Reheater inputs: `InletState`, `TempReheat`.
Outputs: state bus (`BoilerState` / `ReheatState`), `Specific Heat`, `Heat input rate`.

1. **Bus Selector** pulls `P`, `h` (inlet enthalpy), `mdot` from the inlet state.
2. **state_P_T(P, T)** (MATLAB Function) returns `h, s, v` at `(P, T)`. The
   pressure stays the same as at the inlet.
3. **Sum** gives `q = h_out − h_in`. **Product** gives `Q̇ = mdot · q`.
4. **Bus Creator** builds `{P, h, T, s, v, x, mdot}`, with `x` from a `NaN` Constant.

### HP Turbine (state 3 → state 4) and LP Turbine (state 5 → state 6)

Inputs: `InletState`, `Outlet P`, `Efficiency`.
Outputs: `OutletState`, `Work`.

1. **Bus Selector** pulls `h`, `s`, `mdot` from `InletState`.
2. **turbine_expand(h_in, s_in, P_out, eta)** (MATLAB Function):
   - `h_s = XSteam('h_ps', P_out, s_in)`, the isentropic exit enthalpy
   - `w_t = η_t · (h_in − h_s)`, `h_out = h_in − w_t`
   - `T, s, v` at `(P_out, h_out)`. `x` is the quality if inside the dome, else `NaN`.
3. **Bus Creator** builds `OutletState = {P, h, T, s, v, x, mdot}`.
4. `Work` outport = `w_t` (actual).

## Bus layouts

All buses are virtual. Element names come from the signal line names.

Every state bus (`CondenserState`, `PumpedState`, `BoilerState`,
`HPTurbineState`, `ReheatState`, `LPTurbineState`) has the same elements in the
same order:

`P, h, T, s, v, x, mdot`

## Results (simulated 2026-12-14)

| State | P [kPa] | T [°C] | h [kJ/kg] | s [kJ/(kg·K)] | x |
|---|---|---|---|---|---|
| 1 | 10 | 45.81 | 191.81 | 0.6492 | 0 |
| 2 | 8000 | 46.56 | 201.90 | 0.6556 | – |
| 3 | 8000 | 480.00 | 3349.5 | 6.6611 | – |
| 4 | 700 | 194.85 | 2833.7 | 6.8636 | – |
| 5 | 700 | 440.00 | 3353.8 | 7.7588 | – |
| 6 | 10 | 50.85 | 2593.6 | 8.1792 | – (superheated) |

| Quantity | Value |
|---|---|
| HP turbine work | 515.86 kJ/kg |
| LP turbine work | 760.19 kJ/kg |
| Pump work (actual, h₂ − h₁) | 10.09 kJ/kg |
| Net work | 1265.96 kJ/kg, **6.33 MW** |
| Heat in, boiler | 3147.62 kJ/kg, 15.74 MW |
| Heat in, reheater | 520.14 kJ/kg, 2.60 MW |
| Heat rejected | 2401.81 kJ/kg, 12.01 MW |
| Thermal efficiency | **34.5 %** (33.2 % without reheat) |
| Energy balance `q_in − q_out − w_net` | 0 |

These match an independent calculation with XSteam exactly.

State 6 is slightly **superheated**: 50.85 °C against a saturation temperature
of 45.81 °C at 10 kPa. With 85 % turbine efficiency and reheat to 440 °C, the LP
expansion ends just outside the dome, so there's no moisture at the turbine
exhaust. A lower `T_reheat` or a higher `eta_turbine` would bring it back into
the wet region.

## Change log

| Date | Change |
|---|---|
| 2026-12-14 | Root Bus Selector selected nonexistent `signal1`, `signal2` (compile error). Repointed to `T, s`, then removed along with the unconnected To Workspace block, since the outports now log every state. |
| 2026-12-14 | Pump `Sum` signs `+−` → `−+`. ΔP was negative, which made the pump lower the enthalpy. |
| 2026-12-14 | Added **Turbine** and **Condenser** subsystems and Constant8 (`η_t = 0.85`). Condenser output now feeds the Pump. The hardcoded state-1 constants (`191.81`, `0.001010`) and their Bus Creator were removed. Added outports 5–10. |
| 2026-12-14 | Re-laid out the top level in Rankine schematic order (Boiler → Turbine → Condenser → Pump, clockwise) with mirrored Pump and Condenser blocks. Renamed the Constant blocks after the parameters they hold. Added the `[P_cond]` Goto/From, `State 1`–`4` line labels and a title. Renamed outport 4 `Work` → `Pump Work`. No change to the equations or results. |
| 2026-12-14 | Added **single reheat**. Turbine renamed **HP Turbine** (ports `InletState`, `Outlet P`, `OutletState`). Added a **Reheater** (copy of the Boiler) and an **LP Turbine** (copy of the Turbine), plus `P_reheat = 700 kPa`, `T_reheat = 440 °C` and an `[eta_turbine]` Goto/From. Lines renumbered `State 1`–`6`. Outports `TurbineState` → `HPTurbineState` and `Turbine Work` → `HP Turbine Work`. Added outports 11–15. `PlotRankineTs` updated for six states. |
| 2026-12-14 | Re-laid out the inside of all six subsystems. Renamed `MATLAB Function1` → `state_P_T` (Boiler, Reheater) and `MATLAB Function2` → `state_P_h` (Pump), and hid the redundant block names on the MATLAB Function, Bus Creator and Bus Selector blocks. Boiler and Reheater Bus Creator inputs reordered to `P, h, T, s, v, x, mdot`, so every state bus now has the same layout. No change to results. |

## Known issues / next steps

1. **Pump `Work` outport is the isentropic work** `v·ΔP` (8.07 kJ/kg), not the
   actual work `v·ΔP/η` (10.09 kJ/kg). `PlotRankineTs` uses `h₂ − h₁` instead.
2. **Parameters are literals** in Constant blocks. They duplicate
   `InitSystemParameters.m` instead of referencing variables, and no model
   callback runs that script. `InitSystemParameters.m` also has no `P_reheat` or
   `T_reheat` yet.
3. **`InitSystemParameters.m`** runs `clearvars` partway through, which deletes
   the parameters it just defined, and it overwrites `T_boiler` with an array.
   Fix that before wiring the model to it.
4. **`BoilerState.x` / `ReheatState.x` are always `NaN`.** That's fine for
   superheated steam, but wrong if the set temperature is at or below T_sat.
5. **"Specific Heat"** (Boiler and Reheater outputs) is really specific heat
   *input* `q`, not a heat capacity.
6. Solver is variable-step with stop time 10 s. With constant inputs, every
   time step gives the same result.
