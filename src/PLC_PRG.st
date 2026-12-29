PROGRAM PLC_PRG
VAR
    Part_Present    : BOOL; (*Se detecta una pieza en la estación del robot si TRUE; no hay ninguna pieza si FALSE*)
    Quality_OK      : BOOL; (*Sensor inductivo: TRUE si detecta el inserto metálico*)
    Quality_Latched : BOOL; (*Registro de la calidad de la pieza cuando llega a la estación del robot*)
    Cycle_Active    : BOOL; (*Hay un ciclo de clasificación en curso si TRUE*)
    Robot_Home      : BOOL := TRUE; (*El robot simulado está en su posición inicial si TRUE*)
    Robot_Done      : BOOL; (*El robot confirma que terminó el ciclo si TRUE*)
    Robot_Start     : BOOL; (*Orden del PLC al robot simulado*)
    Good_Count      : INT;
    Bad_Count       : INT;
    Edge_Position   : R_TRIG; (*Detección de flancos ascendentes. Edge_Position es sólo cómo se llama la variable que los detecta*)
    Edge_RobotDone  : R_TRIG; (*Detección de flancos ascendentes de Robot_Done*)
END_VAR

Edge_Position(CLK := Part_Present);
Edge_RobotDone(CLK := Robot_Done);

IF Edge_Position.Q THEN
    Quality_Latched := Quality_OK;
    Cycle_Active := TRUE;
    Robot_Start := FALSE;
END_IF;

IF Cycle_Active AND Robot_Home AND NOT Robot_Done THEN
    Robot_Start := TRUE;
END_IF;

IF Edge_RobotDone.Q AND Cycle_Active THEN
    IF Quality_Latched THEN
        Good_Count := Good_Count + 1;
    ELSE
        Bad_Count := Bad_Count + 1;
    END_IF;
    Cycle_Active := FALSE;
    Robot_Start := FALSE;
END_IF;
END_PROGRAM
