# I/O table

Shared signal table bridging the electrical panel layer (CADe_SIMU) and the sequence program (CODESYS Structured Text). The same names are used in both layers.

## Inputs

| Address | Device | Signal | Meaning |
|---|---|---|---|
| I0.0 | S1 | `Start_PB` | Start pushbutton, TRUE while pressed |
| I0.1 | S0 | `Stop_PB` | Stop pushbutton (see note) |
| I0.2 | S.E | `EStop_OK` | Emergency stop NC contact, TRUE = not actuated |
| I0.3 | S2 | `Guard_Closed` | Guard switch, TRUE = guard closed |
| I0.4 | S3 | `Reset_PB` | Reset pushbutton, TRUE while pressed |
| I0.5 | B1 | `Part_Present` | Photoelectric sensor, TRUE = part in position |
| I0.6 | B2 | `Quality_OK` | Inductive sensor detecting the steel insert; only valid with the part clamped |
| I0.7 | B3 | `Clamp_Closed` | Magnetic reed switch on the clamp cylinder |
| I1.0 | B4 | `Box_Full` | Full-box sensor |
| I1.1 | B5 | `Air_Pressure_OK` | Pneumatic pressure switch, TRUE = pressure healthy |
| I1.2 | — | `Robot_Home` | Signal from the robot controller, TRUE = robot at home |
| I1.3 | — | `Robot_Done` | Signal from the robot controller, TRUE = robot cycle finished |
| I1.4 | F1 | `Conveyor_Thermal_OK` | Thermal relay auxiliary contact, TRUE = not tripped. Reserved in the panel layer; the current program does not read it yet |

## Outputs

| Address | Device | Signal | Meaning |
|---|---|---|---|
| Q0.0 | KM1 | `Conveyor_Motor` | Conveyor motor contactor |
| Q0.1 | EV | `Clamp_Cylinder` | Clamp cylinder solenoid valve |
| Q0.2 | — | `Robot_Start` | Start order to the robot controller |
| Q0.3 | H1 | `Green_Light` | Green pilot light |
| Q0.4 | H2 | `Amber_Light` | Amber pilot light |
| Q0.5 | H3 | `Red_Light` | Red pilot light |

## Notes

- **Stop pushbutton:** on a real machine it is usually wired NC, so the input is TRUE at rest and drops when pressed (a broken wire also stops the machine). The simulation uses the opposite convention, TRUE while pressed. This is a known, documented difference between the simulated program and real wiring.
- **Robot signals:** `Robot_Home` and `Robot_Done` come from the robot controller on a real cell; in the simulation they are generated inside the program with timers. `Robot_Start` is the PLC's order to the robot. Together they form the handshake.
- **Safety:** emergency stop and guard monitoring on a real machine would use proper safety components and architecture; the standard program would receive their status to sequence and announce. Nothing here is safety-rated.
