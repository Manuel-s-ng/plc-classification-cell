# Test results

Verified in CODESYS V3.5 SP22 Patch 6 integrated simulation on 2026-12-28. Input values were written once with **Depuración → Escribir valores** (Write Values), not forced, and each result was predicted before applying the change.

| Test | Expected | Result |
|---|---|---|
| Good part arrives with `Quality_OK = TRUE` | `Quality_Latched = TRUE`, cycle active, robot order issued | Pass |
| Quality sensor changes after latching a good part | `Quality_Latched` stays `TRUE` | Pass |
| Robot completes the good part | `Good_Count = 1`, `Bad_Count = 0`, cycle closed | Pass |
| New part arrives while the previous `Robot_Done` is still `TRUE` | Defective quality latched, but no new robot order until the confirmation is cleared | Pass |
| Robot ready again after clearing `Robot_Done` | New robot order issued | Pass |
| Quality sensor changes after latching a defective part | `Quality_Latched` stays `FALSE` | Pass |
| Robot completes the defective part while the sensor reads `TRUE` again | `Bad_Count = 1`, `Good_Count` stays `1` | Pass |

Final evidence: `Good_Count = 1`, `Bad_Count = 1`, `Quality_Latched = FALSE` with `Quality_OK = TRUE`, `Cycle_Active = FALSE`, `Robot_Start = FALSE`, `Robot_Done = TRUE`, compilation finished with 0 errors.

## Simulated robot with work timer (2026-12-29)

The simulated robot was automated so `Robot_Home` drops when the cycle starts and returns when it ends, with `Robot_Done` raised and withdrawn by the simulation. A 3-second TON (timer on-delay) was then added as the robot's work time.

| Test | Expected | Result |
|---|---|---|
| Automatic robot cycle, good and defective parts | Counters advance from 2/2 to 3/3 with no manual `Robot_Home`/`Robot_Done` writes | Pass |
| Good part with 3-second work timer | Counted only after the delay, `Robot_Home` back to `TRUE` | Pass |
| Defective part with 3-second work timer | Counted only after the delay, `Good_Count = 1`, `Bad_Count = 1`, 0 compile errors | Pass |

## Fault memory and conscious reset (2026-12-30)

`Fault_Latched` is set by an actuated emergency stop (`EStop_OK = FALSE`) or an open guard (`Guard_Closed = FALSE`). It cancels the cycle and withdraws the robot order. Clearing the cause does not clear the memory; re-arming needs a fresh rising edge of `Reset_PB` with no cause present, and re-arming does not restart the cell.

| Test | Expected | Result |
|---|---|---|
| Guard opened | `Fault_Latched = TRUE`, `Fault_Lamp = TRUE`, cycle and robot order cancelled | Pass |
| Reset pressed with the guard still open | Fault stays latched | Pass |
| Guard closed again, no reset | `Fault_Latched` and `Fault_Lamp` stay `TRUE` | Pass |
| Fresh Reset press with no cause | Fault and lamp cleared, cycle and robot order stay `FALSE` | Pass |
| Reset held while the guard is closed | No re-arm; the press made with the cause present is consumed | Pass |
| Reset released and pressed again | Fault cleared | Pass |
| New part arrives during a fault | Part not accepted, no cycle, no robot order | Pass |
| Reset with the part still present | Fault cleared, cycle does not restart without a new `Part_Present` edge | Pass |
| Part removed and presented again | New cycle runs, good part counted after the 3-second robot time | Pass |
| Guard opened during the robot's timed work | Cycle aborted, timer reset, counters do not move | Pass |
| Guard closed and Reset pressed after that fault | Fault cleared and simulated robot back home, cycle does not restart on its own | Pass |

## Complete cell: formal test cases (2026-12-31)

The full seven-state machine (`IDLE`, `RUNNING`, `POSITION`, `ROBOT_PICK`, `COUNT`, `RELEASE`, `ALARM`) was tested against the 10 formal cases. Quality is latched on the rising edge of `Clamp_Closed`; counting happens in the `COUNT` state on robot completion; outputs are derived from the state.

| # | Test | Expected | Result |
|---|---|---|---|
| 1 | Start with everything healthy, good part | Full cycle, `Good_Count` +1, cell waits in `RELEASE` | Pass |
| 2 | Defective part (no steel insert) | Full cycle, `Bad_Count` +1 | Pass |
| 3 | `Quality_OK` changed during `ROBOT_PICK` | Counter uses the latched value, not the new sensor reading | Pass |
| 4 | `Box_Full` during the cycle | Part finishes and counts, cell stops in `IDLE`, amber light, no alarm | Pass |
| 5 | Guard opened in `RUNNING` | Immediate stop, red light, fault latched in `ALARM` | Pass |
| 6 | Reset with the guard still open | No re-arm; cell stays in `ALARM` | Pass |
| 7 | Correct reset | Cell goes to `IDLE` and does not start by itself; Start is required | Pass |
| 8 | Robot never answers (`Sim_Robot_Fail`) | After 10 s, timeout alarm; part not counted; reset recovers to `IDLE` | Pass |
| 9 | Start without air pressure | Cell does not run; `ALARM` with red light | Pass |
| 10 | Stop pressed in `RUNNING` | Ordered stop to `IDLE`, amber light, no alarm | Pass |

Result: **10/10 pass.**


## Jam watchdog cases (2026-12-31)

| # | Case | Expected | Result |
|---|---|---|---|
| 11 | Clamp never closes (`Sim_Clamp_Fail = TRUE`) | After 15 s in POSITION: `Jam_Latched` and `Fault_Latched` TRUE, ALARM, red light, counters unmoved; reset after clearing the cause returns to IDLE without restarting | Pass |
| 12 | Part never leaves RELEASE | After 15 s: jam fault latched, ALARM; the part had already counted | Pass |
| 13 | Normal cycle, part removed promptly | No jam; cell returns to RUNNING, timer reset | Pass |
