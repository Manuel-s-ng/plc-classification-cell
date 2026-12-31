# Electrical panel layer (CADe_SIMU)

The panel drawings for the classification cell, made in CADe_SIMU. The sequence program lives in CODESYS; the shared [I/O table](io-table.md) bridges both layers with the same signal names. There is no co-simulation: each layer is simulated separately.

## Inputs

Pushbuttons (start S1, stop S0, reset S3), emergency stop, guard switch, sensors B1–B5 through auxiliary relays KA1–KA5, thermal relay auxiliary contact F1 (95-96) and the robot controller interface (`Robot_Home`, `Robot_Done`).

![Panel inputs, first half](../images/cade-inputs-1.png)

![Panel inputs, second half](../images/cade-inputs-2.png)

## Outputs

Conveyor contactor KM1, clamp solenoid valve EV, start order to the robot controller and pilot lights H1–H3.

![Panel outputs](../images/cade-outputs.png)

## Power circuit

Three-phase conveyor motor with protection, contactor KM1 and thermal relay F1. The same thermal relay whose auxiliary contact is wired to I1.4 (`Conveyor_Thermal_OK`, reserved in the panel layer and not yet read by the program).

![Conveyor power circuit](../images/cade-power.png)
