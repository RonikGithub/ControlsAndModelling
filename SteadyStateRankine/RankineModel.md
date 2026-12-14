# RankineModel.slx

Steady-state simple Rankine cycle with a non-ideal pump and turbine.
Last updated 2026-12-14.

**Status: complete closed cycle (1 → 2 → 3 → 4 → 1). Compiles and simulates
with no unconnected ports or lines.** Run `PlotRankineTs` to simulate and draw the T-s diagram.

| State | Where | Description |
|---|---|---|
| 1 | `CondenserState` | Saturated liquid at condenser pressure (pump inlet) |
| 2 | `PumpedState` | Compressed liquid at boiler pressure (boiler inlet) |
| 3 | `BoilerState` | Superheated steam at boiler pressure, T_boiler (turbine inlet) |
| 4 | `TurbineState` | Wet steam at condenser pressure (condenser inlet) |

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

```mermaid
flowchart LR
    PC["Constant1 = 10<br/>P_cond"] --> TURB
    PC --> COND
    MD["Constant4 = 5<br/>mdot"] --> COND
    COND["Condenser"] -- "CondenserState (1)" --> PUMP["Pump"]
    PB["Constant5 = 8000<br/>Boiler P"] --> PUMP
    EP["Constant6 = 0.8<br/>pump efficiency"] --> PUMP
    PUMP -- "PumpedState (2)" --> BOIL["Boiler"]
    TB["Constant7 = 480<br/>TempBoiler"] --> BOIL
    BOIL -- "BoilerState (3)" --> TURB["Turbine"]
    ET["Constant8 = 0.85<br/>turbine efficiency"] --> TURB
    TURB -- "TurbineState (4)" --> COND
```

The loop closes visually, but Simulink sees **no algebraic loop**. State 1 is
saturated liquid, so it depends only on the condenser pressure constant (and
`mdot` on its constant), not on the turbine exit state. The turbine exit state
feeds only the condenser's heat-rejection calculation.

### Inputs (Constant blocks)

| Block | Value | Meaning | Feeds |
|---|---|---|---|
| Constant1 | `10` | Condenser pressure, kPa | Turbine `Condenser P`, Condenser `Condenser P` |
| Constant4 | `5` | Mass flow, kg/s | Condenser `mdot` |
| Constant5 | `8000` | Boiler pressure, kPa | Pump `Boiler P` |
| Constant6 | `0.8` | Pump isentropic efficiency | Pump `Efficiency` |
| Constant7 | `480` | Boiler exit temperature, °C | Boiler `TempBoiler` |
| Constant8 | `0.85` | Turbine isentropic efficiency | Turbine `Efficiency` |

### Outports (logged to `yout`)

| # | Outport | Source | Unit |
|---|---|---|---|
| 1 | BoilerState | Boiler | bus (state 3) |
| 2 | Specific Heat | Boiler, `q_in = h₃ − h₂` | kJ/kg |
| 3 | Heat input rate | Boiler, `mdot · q_in` | kW |
| 4 | Work | Pump, isentropic `v₁ · ΔP` (see known issues) | kJ/kg |
| 5 | PumpedState | Pump | bus (state 2) |
| 6 | TurbineState | Turbine | bus (state 4) |
| 7 | CondenserState | Condenser | bus (state 1) |
| 8 | Turbine Work | Turbine, `h₃ − h₄` | kJ/kg |
| 9 | Specific Heat Out | Condenser, `q_out = h₄ − h₁` | kJ/kg |
| 10 | Heat rejection rate | Condenser, `mdot · q_out` | kW |

## Subsystems

### Condenser (state 4 → state 1)

Inputs: `TurbineState`, `Condenser P`, `mdot`.
Outputs: `CondenserState`, `Specific Heat Out`, `Heat rejection rate`.

1. **saturated_liquid(P)** (MATLAB Function) returns `T = Tsat`, `h = h_f`,
   `s = s_f`, `v = v_f`, `x = 0` at `P`.
2. **Bus Creator** builds `CondenserState = {P, h, T, s, v, x, mdot}`, with `mdot` from
   the `mdot` inport.
3. **Bus Selector** pulls `h` (h₄) and `mdot` from `TurbineState`.
4. **Sum** (`+−`) gives `q_out = h₄ − h₁`.
5. **Product** gives `Q̇_out = mdot · q_out`.

### Pump (state 1 → state 2)

Inputs: `State` (← `CondenserState`), `Boiler P`, `Efficiency`.
Outputs: `PumpedState`, `Work`.

1. **Bus Selector** pulls `P`, `h`, `v`, `mdot` from `State`.
2. **Sum** (`−+`) gives `ΔP = Boiler P − P`.
3. **Product** gives `w_s = v · ΔP`, the isentropic work.
4. **Divide** gives `w_s / η_p`, the actual work.
5. **Sum1** gives `h₂ = h₁ + w_s / η_p`.
6. **MATLAB Function2** `state_P_h(P, h)` returns `T, s, v, x` at `(Boiler P, h₂)`.
7. **Bus Creator** builds `PumpedState = {P, h, T, s, v, x, mdot}`.
8. `Work` outport = `w_s` (isentropic).

### Boiler (state 2 → state 3)

Inputs: `PumpOutState`, `TempBoiler`.
Outputs: `BoilerState`, `Specific Heat`, `Heat input rate`.

1. **Bus Selector** pulls `P`, `h` (h₂), `mdot`.
2. **MATLAB Function1** `state_P_T(P, T)` returns `h, s, v` at `(P, TempBoiler)`.
3. **Sum** gives `q_in = h₃ − h₂`. **Product** gives `Q̇_in = mdot · q_in`.
4. **Bus Creator** builds `BoilerState = {P, T, h, s, v, mdot, x}`, with `x` from a
   `NaN` Constant.

### Turbine (state 3 → state 4)

Inputs: `BoilerState`, `Condenser P`, `Efficiency`.
Outputs: `TurbineState`, `Work`.

1. **Bus Selector** pulls `h` (h₃), `s` (s₃), `mdot`.
2. **turbine_expand(h_in, s_in, P_out, eta)** (MATLAB Function):
   - `h₄s = XSteam('h_ps', P_out, s₃)`, the isentropic exit enthalpy
   - `w_t = η_t · (h₃ − h₄s)`, `h₄ = h₃ − w_t`
   - `T, s, v` at `(P_out, h₄)`. `x` is the quality if inside the dome, else `NaN`.
3. **Bus Creator** builds `TurbineState = {P, h, T, s, v, x, mdot}`.
4. `Work` outport = `w_t` (actual).

## Bus layouts

All buses are virtual. Element names come from the signal line names.

| Bus | Elements, in order |
|---|---|
| `CondenserState`, `PumpedState`, `TurbineState` | `P, h, T, s, v, x, mdot` |
| `BoilerState` | `P, T, h, s, v, mdot, x` (original layout, left unchanged) |

Blocks select elements by name, so the different order in `BoilerState` is harmless.

## Results (simulated 2026-12-14)

| State | P [kPa] | T [°C] | h [kJ/kg] | s [kJ/(kg·K)] | x |
|---|---|---|---|---|---|
| 1 | 10 | 45.81 | 191.81 | 0.6492 | 0 |
| 2 | 8000 | 46.56 | 201.90 | 0.6556 | – |
| 3 | 8000 | 480.00 | 3349.5 | 6.6611 | – |
| 4 | 10 | 45.81 | 2295.4 | 7.2443 | 0.879 |

| Quantity | Value |
|---|---|
| Turbine work | 1054.17 kJ/kg |
| Pump work (actual, h₂ − h₁) | 10.09 kJ/kg |
| Net work | 1044.08 kJ/kg, **5.22 MW** |
| Heat in | 3147.62 kJ/kg, 15.74 MW |
| Heat rejected | 2103.55 kJ/kg, 10.52 MW |
| Thermal efficiency | **33.2 %** |
| Energy balance `q_in − q_out − w_net` | 0 |

These match an independent calculation with XSteam to within 0.03 kJ/kg. The
pump uses `v·ΔP` instead of `h(P₂, s₁)`, which accounts for that small difference.

## Change log

| Date | Change |
|---|---|
| 2026-12-14 | Root Bus Selector selected nonexistent `signal1`, `signal2` (compile error). Repointed to `T, s`, then removed along with the unconnected To Workspace block, since the outports now log every state. |
| 2026-12-14 | Pump `Sum` signs `+−` → `−+`. ΔP was negative, which made the pump lower the enthalpy. |
| 2026-12-14 | Added **Turbine** and **Condenser** subsystems and Constant8 (`η_t = 0.85`). Condenser output now feeds the Pump. The hardcoded state-1 constants (`191.81`, `0.001010`) and their Bus Creator were removed. Added outports 5–10. |

## Known issues / next steps

1. **Pump `Work` outport is the isentropic work** `v·ΔP` (8.07 kJ/kg), not the
   actual work `v·ΔP/η` (10.09 kJ/kg). `PlotRankineTs` uses `h₂ − h₁` instead.
2. **Parameters are literals** in Constant blocks. They duplicate
   `InitSystemParameters.m` instead of referencing `P_boiler`, `P_cond`, `T_boiler`,
   `eta_pump`, `eta_turbine` and `mdot`. No model callback runs that script.
3. **`InitSystemParameters.m`** runs `clearvars` partway through, which deletes
   the parameters it just defined, and it overwrites `T_boiler` with an array.
   Fix that before wiring the model to it.
4. **`BoilerState.x` is always `NaN`.** That's fine for superheated steam, but wrong
   if `TempBoiler` is set at or below T_sat.
5. **"Specific Heat"** (Boiler output) is really `q_in`, specific heat *input*.
6. Solver is variable-step with stop time 10 s. With constant inputs, every
   time step gives the same result.
