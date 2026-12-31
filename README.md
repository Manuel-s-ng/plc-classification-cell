# Simulated Classification Cell with Robot Handshake

A PLC portfolio project built while studying **Sistemas Electrotécnicos y Automatizados (SEA)** in Logroño, Spain. It simulates a small classification cell: parts arrive on a conveyor, an inductive sensor checks for a steel insert inside a plastic part, and a simulated robot sorts each part into a good-parts or bad-parts count.

The point of the project is not the simulation itself, but the control logic a real cell needs: remembering a quality result at the right instant, counting only finished cycles, sequencing the whole cycle through an explicit state machine, and latching faults so the cell can only be re-armed by a conscious operator action.

## Architecture

The project is deliberately split into two layers, bridged by a shared I/O table:

- **CADe_SIMU** — the electrical panel: power circuits, wired logic and protection, including the conveyor motor power circuit and thermal relay protection. Drawings in [docs/electrical-panel.md](docs/electrical-panel.md).
- **CODESYS V3.5 (Structured Text, IEC 61131-3)** — the sequence program, run in the integrated simulation.
- **Shared I/O table** — the same signal names and addresses in both layers, so the panel drawing and the program describe the same machine: [docs/io-table.md](docs/io-table.md). There is no co-simulation; each layer is simulated separately.

## Design decisions

- **Quality is latched, not read live.** When the clamp cylinder closes on the part, the program copies the quality sensor result into `Quality_Latched`. The counters later read that memory, never the sensor itself, so a sensor already seeing the next part cannot misclassify the current one.
- **The quality sensor is inductive.** The part is plastic with a steel insert; the sensor detects the insert. Its reading is only valid with the part present and clamped, which is why quality is latched on the rising edge of `Clamp_Closed`, the magnetic reed switch confirming the cylinder has closed.
- **The PLC and robot coordinate through a handshake.** A handshake is an agreed exchange of signals: the PLC raises `Robot_Start` only when a cycle is active and the robot is home; the robot answers with `Robot_Done`, and only then does the PLC count the part and withdraw `Robot_Start`.
- **Counting happens on `Robot_Done`.** Good/bad counters increment on the rising edge of the robot's completion signal, so they count finished classifications, not parts that were merely inspected and released. If the robot failed after release, the count would not have moved.
- **The simulated robot takes time.** The robot is simulated inside the program: when the PLC raises `Robot_Start`, `Robot_Home` drops and a 3-second on-delay timer (TON, *timer on-delay*) stands in for the robot's work. Only when the timer finishes does the simulation raise `Robot_Done`, so counting waits for the end of the cycle instead of happening the instant the part is inspected.
- **Faults latch and reset is conscious.** An actuated emergency stop or an open guard sets `Fault_Latched`, cancels the cycle and withdraws the robot order. Clearing the cause does not clear the memory: re-arming needs a fresh rising edge of `Reset_PB` after the cause has gone, so holding Reset while closing the guard cannot re-arm the cell. Re-arming never restarts a cycle, and a part already present does not relaunch one without a new arrival edge.
- **One start pushbutton.** The state sequence is `ALARM → IDLE → RUNNING`: Reset (with the cause cleared) returns the cell to IDLE, and the single Start pushbutton takes it from IDLE to RUNNING. Resetting a fault never starts the machine, and Start does nothing in ALARM.
- **Explicit state machine.** Seven states (`IDLE`, `RUNNING`, `POSITION`, `ROBOT_PICK`, `COUNT`, `RELEASE`, `ALARM`) governed by a `CASE`. Outputs are derived from the state at the end of the program, so the conveyor cannot stay running in ALARM through a forgotten assignment.
- **Ordered stop and full box are not faults.** Stop in `RUNNING` stops at once; mid-cycle the request is latched and the current part finishes and counts before the cell returns to IDLE. A full box behaves the same way and leaves the cell in IDLE with the amber light.
- **Robot watchdog.** If the robot does not answer within 10 seconds, a latched timeout becomes a fault cause and the cell goes to ALARM without counting the part. Reset checks only external causes (emergency stop, guard, air pressure) and clears the internal timeout memory itself, so recovery from a timeout cannot deadlock.

- **Jam watchdog.** Two states wait for something physical: `POSITION` waits for the clamp to close and `RELEASE` waits for the part to leave. One 15-second timer watches both (it resets between them, through `ROBOT_PICK` and `COUNT`); if either wait overruns, a latched jam fault sends the cell to ALARM with the same conscious reset.

## Evidence

![CODESYS simulation after the good/bad counting tests](images/codesys-block3-counters.png)

![Simulated robot with 3-second work timer after good and defective parts](images/codesys-robot-timer.png)

![Fault still latched after the guard is closed again](images/codesys-block4-fault-latched.png)

![Fault cleared by reset, cycle not restarting with the part still present](images/codesys-block4-reset-no-restart.png)

![Good part counted, cell in RELEASE waiting for the part to leave](images/codesys-block5-good-part-release.png)

![Defective part counted as bad, quality latched FALSE](images/codesys-block5-defective-part.png)

![Full box: part finished, cell back in IDLE with amber light](images/codesys-block5-box-full-idle.png)

![Robot timeout latched as a fault, cell in ALARM](images/codesys-block5-robot-timeout-alarm.png)

![No air pressure: Start cannot run the cell, ALARM with red light](images/codesys-block5-no-air-alarm.png)

## Verified behaviour

Each behaviour below was tested in simulation, predicting the result before writing input values:

| Behaviour | Result |
|---|---|
| Quality latch, good part (`Quality_OK = TRUE` at arrival) | `Quality_Latched = TRUE` |
| Quality latch, defective part (`Quality_OK = FALSE` at arrival) | `Quality_Latched = FALSE` |
| Counting after robot handshake | `Good_Count = 1`, `Bad_Count = 1` |
| Defective part counted while the sensor already reads `TRUE` again | Counted as bad, from the latched memory |
| Simulated robot cycle (automatic `Robot_Home`/`Robot_Done`) | Counters advanced from 2/2 to 3/3 with no manual signal writes |
| 3-second robot work time (TON) | Good and defective parts counted only after the delay; `Robot_Home` returned to `TRUE`, 0 compile errors |
| Guard closed again after a fault | `Fault_Latched` and `Fault_Lamp` stayed `TRUE`: closing the guard does not re-arm the cell |
| Reset held while the cause clears | No re-arm; a fresh Reset press was required afterwards |
| Reset after the cause cleared, part still present | Fault cleared, but `Cycle_Active` and `Robot_Start` stayed `FALSE`: re-arming does not restart |
| Fault during the robot's timed work | Cycle aborted, timer reset, counters did not move |
| Complete cell, 10 formal test cases (2026-12-31) | 10/10 pass: good and defective parts, quality changed during `ROBOT_PICK` still counted from the latch, full box, guard opened, reset with cause present, correct reset without restart, robot timeout, start without air pressure, ordered stop |
| Clamp never closes (`Sim_Clamp_Fail`) | After 15 s in `POSITION`, jam fault latched, ALARM, counters unmoved |
| Part never leaves | After 15 s in `RELEASE`, jam fault latched, ALARM; the part had already counted, correctly |
| Normal cycle after the jam watchdog | No false jam; cell back to `RUNNING`, timer reset for the next part |

## Current state and next steps

Done: electrical panel layer in CADe_SIMU, quality memory, robot handshake with counting, a simulated robot with a 3-second work timer, fault memory with conscious reset, and the full seven-state machine `IDLE → RUNNING → POSITION → ROBOT_PICK → COUNT → RELEASE` with `ALARM`, ordered stop, full-box handling, air-pressure monitoring, a 10-second robot watchdog and a 15-second jam watchdog, all in CODESYS Structured Text. The complete cell passes its 10 formal test cases plus the three jam cases.

Next: extend the same states and counters to a SCADA screen and a small data log.

## Honest limits

This is simulated logic, not a certified safety function. On a real machine, emergency stop and guard monitoring would use proper safety components and architecture; the standard PLC program would receive their status to sequence and announce. Nothing here is presented as safety-rated.
