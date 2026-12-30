PROGRAM PLC_PRG
VAR
    Part_Present    : BOOL; (*Se detecta una pieza en la estación del robot si TRUE; no hay ninguna pieza si FALSE*)
    Quality_OK      : BOOL; (*Sensor de calidad que se activa cuando el cilindro atrapa la pieza en su lugar*)
    Quality_Latched : BOOL; (*Registro de la calidad de la pieza cuando llega a la estación del robot*)
    Cycle_Active    : BOOL; (*Toma valor positivo desde que el robot empieza a funcionar hasta que termina*)
    Robot_Home      : BOOL := TRUE; (*El robot está listo para recibir una orden*) (*Lo de "BOOL := TRUE" es para que el valor con el que empiece sea TRUE*)
    Robot_Done      : BOOL; (*Confirmación de que el robot ha terminado su parte*)
    Robot_Start     : BOOL; (*Orden del PLC para que se active el robot*)
    EStop_OK        : BOOL := TRUE; (*TRUE si la emergencia no está actuada; FALSE si está actuada*)
    Guard_Closed    : BOOL := TRUE; (*TRUE si el resguardo está cerrado*)
    Reset_PB        : BOOL; (*Pulsador de rearme: TRUE mientras se pulse*)
    Fault_Latched   : BOOL; (*Memoria de fallo: TRUE hasta un rearme consciente sin causa*)
    Fault_Lamp      : BOOL; (*Piloto rojo que anuncia el fallo memorizado*)
    Good_Count      : INT;
    Bad_Count       : INT;
    Edge_Position   : R_TRIG; (*Detección de flancos ascendentes. Edge_Position es sólo cómo se llama la variable que los detecta*)
    Edge_RobotDone  : R_TRIG; (*Detección de flancos ascendentes de Robot_Done*)
    Edge_Reset      : R_TRIG; (*Detección de flancos ascendentes de Reset_PB*)
    Robot_Timer     : TON; (*Simulación: tiempo de trabajo del robot*)
END_VAR

Edge_Position(CLK := Part_Present);
Edge_RobotDone(CLK := Robot_Done);
Edge_Reset(CLK := Reset_PB);

IF (NOT EStop_OK) OR (NOT Guard_Closed) THEN
    Fault_Latched := TRUE;
    Cycle_Active := FALSE;
    Robot_Start := FALSE;
    Robot_Done := FALSE;
ELSIF Edge_Reset.Q AND Fault_Latched THEN
    Fault_Latched := FALSE;
    Robot_Home := TRUE; (* Simulación: el robot vuelve a casa al recuperarse *)
END_IF;

Fault_Lamp := Fault_Latched;

(*Llega una pieza*)
IF Edge_Position.Q AND NOT Fault_Latched THEN
    Quality_Latched := Quality_OK;
    Cycle_Active := TRUE;
    Robot_Start := FALSE;
END_IF;

(*El robot arranca*)
IF Cycle_Active AND Robot_Home AND NOT Robot_Done AND NOT Fault_Latched THEN
    Robot_Start := TRUE;
    Robot_Home := FALSE;
END_IF;

(*Simulación del robot: tarda 3 segundos en clasificar la pieza*)
Robot_Timer(IN := Robot_Start, PT := T#3S);

IF Robot_Timer.Q THEN
    Robot_Done := TRUE;
END_IF;

(*El robot avisa que ha terminado y vuelve a posición inicial (Robot_Home)*)
IF Edge_RobotDone.Q AND Cycle_Active THEN
    Cycle_Active := FALSE;
    Robot_Start := FALSE;
    Robot_Home := TRUE;
    Robot_Done := FALSE;
    IF Quality_Latched THEN
        Good_Count := Good_Count + 1;
    ELSE
        Bad_Count := Bad_Count + 1;
    END_IF;
END_IF;
END_PROGRAM
