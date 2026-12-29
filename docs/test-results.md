# Test results

Verified in CODESYS V3.5 SP22 Patch 6 integrated simulation on 2026-12-28. Input values were written once with **Depuración → Escribir valores** (Write Values), not forced, and each result was predicted before applying the change.

|Test|Expected|Result|
|-|-|-|
|Good part arrives with 'Quality\_OK = TRUE'|'Quality\_Latched = TRUE', cycle active, robot order issued|Pass|
|Quality sensor changes after latching a good part|'Quality\_Latched' stays 'TRUE'|Pass|
|Robot completes the good part|'Good\_Count = 1', 'Bad\_Count = 0', cycle closed|Pass|
|New part arrives while the previous 'Robot\_Done' is still 'TRUE'|Defective quality latched, but no new robot order until the confirmation is cleared|Pass|
|Robot ready again after clearing 'Robot\_Done'|New robot order issued|Pass|
|Quality sensor changes after latching a defective part|'Quality\_Latched' stays 'FALSE'|Pass|
|Robot completes the defective part while the sensor reads 'TRUE' again|'Bad\_Count = 1', 'Good\_Count' stays '1'|Pass|

Final evidence: 'Good\_Count = 1', 'Bad\_Count = 1', 'Quality\_Latched = FALSE' with 'Quality\_OK = TRUE', 'Cycle\_Active = FALSE', 'Robot\_Start = FALSE', 'Robot\_Done = TRUE', compilation finished with 0 errors.

