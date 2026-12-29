# Simulated Classification Cell with Robot Handshake

A PLC portfolio project built while studying **Sistemas Electrotécnicos y Automatizados (SEA)** in Logroño, Spain. It simulates a small classification cell: parts arrive on a conveyor, an inductive sensor checks for a steel insert inside a plastic part, and a simulated robot sorts each part into a good-parts or bad-parts count.

The point of the project is not the simulation itself, but the control logic a real cell needs: remembering a quality result at the right instant, counting only finished cycles, and (next step) latching faults so the cell can only be restarted by a conscious operator action.

## Architecture

The project is deliberately split into two layers, bridged by a shared I/O table:

- **CADe_SIMU** — the electrical panel: power circuits, wired logic and protection, including the conveyor motor power circuit and thermal relay protection.
- **CODESYS V3.5 (Structured Text, IEC 61131-3)** — the sequence program, run in the integrated simulation.
- **Shared I/O table** — the same signal names and addresses in both layers, so the panel drawing and the program describe the same machine. There is no co-simulation; each layer is simulated separately.

## Design decisions

- **Quality is latched, not read live.** When a part arrives, the program copies the quality sensor result into `Quality_Latched`. The counters later read that memory, never the sensor itself, so a sensor already seeing the next part cannot misclassify the current one.
- **The quality sensor is inductive.** The part is plastic with a steel insert; the sensor detects the insert. Its reading is only valid with the part present and clamped, which is why the full cell will latch quality when the clamp closes.
- **The PLC and robot coordinate through a handshake.** A handshake is an agreed exchange of signals: the PLC raises `Robot_Start` only when a cycle is active and the robot is home; the robot answers with `Robot_Done`, and only then does the PLC count the part and withdraw `Robot_Start`.
- **Counting happens on `Robot_Done`.** Good/bad counters increment on the rising edge of the robot's completion signal, so they count finished classifications, not parts that were merely inspected and released. If the robot failed after release, the count would not have moved.
- **One start pushbutton.** The planned state sequence is `ALARM → IDLE → RUNNING`: Reset (with the cause cleared) returns the cell to IDLE, and the single Start pushbutton takes it from IDLE to RUNNING. Resetting a fault never starts the machine.

## Evidence

![CODESYS simulation after the good/bad counting tests](images/codesys-block3-counters.png)

## Verified behaviour

Each behaviour below was tested in simulation, predicting the result before writing input values:

| Behaviour | Result |
|---|---|
| Quality latch, good part (`Quality_OK = TRUE` at arrival) | `Quality_Latched = TRUE` |
| Quality latch, defective part (`Quality_OK = FALSE` at arrival) | `Quality_Latched = FALSE` |
| Counting after robot handshake | `Good_Count = 1`, `Bad_Count = 1` |
| Defective part counted while the sensor already reads `TRUE` again | Counted as bad, from the latched memory |

## Current state and next steps

Done: electrical panel layer in CADe_SIMU, quality memory and robot handshake with counting in CODESYS Structured Text.

Next: fault memory with conscious reset (a cleared cause does not re-arm the cell; Reset does not restart it), then the full state machine `IDLE → RUNNING → POSITION → ROBOT_PICK → COUNT → RELEASE`, with the formal test cases for the complete cell.

## Honest limits

This is simulated logic, not a certified safety function. On a real machine, emergency stop and guard monitoring would use proper safety components and architecture; the standard PLC program would receive their status to sequence and announce. Nothing here is presented as safety-rated.
