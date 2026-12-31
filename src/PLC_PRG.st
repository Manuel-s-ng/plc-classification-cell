PROGRAM PLC_PRG
VAR CONSTANT
    STATE_IDLE       : INT := 0;
    STATE_RUNNING    : INT := 1;
    STATE_POSITION   : INT := 2;
    STATE_ROBOT_PICK : INT := 3;
    STATE_COUNT      : INT := 4;
    STATE_RELEASE    : INT := 5;
    STATE_ALARM      : INT := 6;
END_VAR
VAR
    State           : INT; (*Estado actual de la célula: ver constantes STATE_...*)
    Start_PB        : BOOL; (*Pulsador de marcha: TRUE mientras se pulse*)
    Stop_PB         : BOOL; (*Pulsador de parada ordenada: TRUE mientras se pulse*)
    Stop_Requested  : BOOL; (*Memoria de parada pedida a mitad de ciclo*)
    Part_Present    : BOOL; (*Se detecta una pieza en la estación del robot si TRUE; no hay ninguna pieza si FALSE*)
    Quality_OK      : BOOL; (*Sensor de calidad que se activa cuando el cilindro atrapa la pieza en su lugar*)
    Quality_Latched : BOOL; (*Registro de la calidad de la pieza cuando llega a la estación del robot*)
    Clamp_Closed    : BOOL; (*Reed magnético: TRUE cuando el cilindro ha cerrado sobre la pieza*)
    Cycle_Active    : BOOL; (*Hay un ciclo de clasificación en curso*)
    Robot_Home      : BOOL := TRUE; (*El robot está listo para recibir una orden*) (*Lo de "BOOL := TRUE" es para que el valor con el que empiece sea TRUE*)
    Robot_Done      : BOOL; (*Confirmación de que el robot ha terminado su parte*)
    Robot_Start     : BOOL; (*Orden del PLC para que se active el robot*)
    EStop_OK        : BOOL := TRUE; (*TRUE si la emergencia no está actuada; FALSE si está actuada*)
    Guard_Closed    : BOOL := TRUE; (*TRUE si el resguardo está cerrado*)
    Air_Pressure_OK : BOOL := TRUE; (*TRUE si la presión neumática es correcta*)
    Box_Full        : BOOL; (*TRUE si la caja de piezas está llena*)
    Reset_PB        : BOOL; (*Pulsador de rearme: TRUE mientras se pulse*)
    Fault_Latched   : BOOL; (*Memoria de fallo: TRUE hasta un rearme consciente sin causa*)
    Robot_Timeout_Latched : BOOL; (*Memoria de timeout del robot: causa de fallo hasta el rearme*)
    Jam_Latched     : BOOL; (*Memoria de atasco: causa de fallo hasta el rearme*)
    Sim_Clamp_Fail  : BOOL; (*Simulación: si TRUE, el cilindro nunca cierra. Existe para probar el atasco*)
    Sim_Robot_Fail  : BOOL; (*Simulación: si TRUE, el robot nunca termina. Existe para probar el timeout*)
    Conveyor_Motor  : BOOL; (*Salida: motor de la cinta*)
    Clamp_Cylinder  : BOOL; (*Salida: cilindro de sujeción*)
    Green_Light     : BOOL; (*Piloto verde: célula en marcha*)
    Amber_Light     : BOOL; (*Piloto ámbar: espera o caja llena*)
    Red_Light       : BOOL; (*Piloto rojo: alarma*)
    Good_Count      : INT;
    Bad_Count       : INT;
    Edge_Start      : R_TRIG; (*Detección de flancos ascendentes de Start_PB*)
    Edge_Stop       : R_TRIG; (*Detección de flancos ascendentes de Stop_PB*)
    Edge_Clamp      : R_TRIG; (*Detección de flancos ascendentes de Clamp_Closed*)
    Edge_RobotDone  : R_TRIG; (*Detección de flancos ascendentes de Robot_Done*)
    Edge_Reset      : R_TRIG; (*Detección de flancos ascendentes de Reset_PB*)
    Clamp_Timer     : TON; (*Simulación: tiempo de cierre del cilindro*)
    Robot_Timer     : TON; (*Simulación: tiempo de trabajo del robot*)
    Robot_Watchdog  : TON; (*Vigilancia: el robot debe terminar en 10 segundos*)
    Jam_Timer       : TON; (*Vigilancia: POSITION y RELEASE no pueden durar más de 15 segundos*)
END_VAR

Edge_Start(CLK := Start_PB);
Edge_Stop(CLK := Stop_PB);
Edge_Clamp(CLK := Clamp_Closed);
Edge_RobotDone(CLK := Robot_Done);
Edge_Reset(CLK := Reset_PB);

(* Primero el fallo manda: causa presente o timeout memorizado *)
IF (NOT EStop_OK) OR (NOT Guard_Closed) OR (NOT Air_Pressure_OK)
   OR Robot_Timeout_Latched OR Jam_Latched THEN
    Fault_Latched := TRUE;
    State := STATE_ALARM;
    Robot_Start := FALSE;
    Robot_Done := FALSE;
END_IF;

(* Rearme consciente: a IDLE, nunca a RUNNING. Va en un IF separado, no en
   ELSIF: el timeout es una causa memorizada interna que solo este rearme
   borra, así que no puede bloquearlo; lo que bloquea es una causa externa
   todavía presente *)
IF Edge_Reset.Q AND Fault_Latched
   AND EStop_OK AND Guard_Closed AND Air_Pressure_OK THEN
    Fault_Latched := FALSE;
    Robot_Timeout_Latched := FALSE;
    Jam_Latched := FALSE;
    Stop_Requested := FALSE;
    Robot_Home := TRUE; (* Simulación: el robot vuelve a casa al recuperarse *)
    State := STATE_IDLE;
END_IF;

(* Parada ordenada: inmediata en RUNNING, memorizada a mitad de ciclo *)
IF Edge_Stop.Q AND NOT Fault_Latched THEN
    IF State = STATE_RUNNING THEN
        State := STATE_IDLE;
    ELSIF (State = STATE_POSITION) OR (State = STATE_ROBOT_PICK)
       OR (State = STATE_COUNT) OR (State = STATE_RELEASE) THEN
        Stop_Requested := TRUE;
    END_IF;
END_IF;

(* El CASE no se ejecuta en el mismo ciclo del rearme: aunque Start se pulse
   a la vez que Reset, la célula se queda en IDLE y hace falta una pulsación
   nueva de marcha en un ciclo posterior *)
IF NOT Fault_Latched AND NOT Edge_Reset.Q THEN
    CASE State OF
        STATE_IDLE:
            IF Edge_Start.Q AND NOT Box_Full THEN
                State := STATE_RUNNING;
            END_IF;

        STATE_RUNNING:
            IF Box_Full THEN
                State := STATE_IDLE;
            ELSIF Part_Present THEN
                State := STATE_POSITION;
            END_IF;

        STATE_POSITION:
            (* La calidad se enclava al cerrar el cilindro, con la lectura estable *)
            IF Edge_Clamp.Q THEN
                Quality_Latched := Quality_OK;
                State := STATE_ROBOT_PICK;
            END_IF;

        STATE_ROBOT_PICK:
            IF Robot_Home AND NOT Robot_Done THEN
                Robot_Start := TRUE;
                Robot_Home := FALSE;
            END_IF;
            IF Edge_RobotDone.Q THEN
                State := STATE_COUNT;
            END_IF;

        STATE_COUNT:
            IF Quality_Latched THEN
                Good_Count := Good_Count + 1;
            ELSE
                Bad_Count := Bad_Count + 1;
            END_IF;
            Robot_Start := FALSE;
            Robot_Home := TRUE;
            Robot_Done := FALSE;
            State := STATE_RELEASE;

        STATE_RELEASE:
            IF NOT Part_Present THEN
                IF Box_Full OR Stop_Requested THEN
                    Stop_Requested := FALSE;
                    State := STATE_IDLE;
                ELSE
                    State := STATE_RUNNING;
                END_IF;
            END_IF;
    END_CASE;
END_IF;

(* Salidas derivadas del estado: una sola fuente de verdad *)
Conveyor_Motor := (State = STATE_RUNNING);
Clamp_Cylinder := (State = STATE_POSITION) OR (State = STATE_ROBOT_PICK) OR (State = STATE_COUNT);
Cycle_Active := (State = STATE_POSITION) OR (State = STATE_ROBOT_PICK)
             OR (State = STATE_COUNT) OR (State = STATE_RELEASE);
Green_Light := (State = STATE_RUNNING) OR (State = STATE_POSITION)
            OR (State = STATE_ROBOT_PICK) OR (State = STATE_COUNT) OR (State = STATE_RELEASE);
Amber_Light := (State = STATE_IDLE);
Red_Light := (State = STATE_ALARM);

(* Simulación del cilindro: tarda 1 segundo en cerrar *)
Clamp_Timer(IN := Clamp_Cylinder, PT := T#1S);
IF Clamp_Timer.Q AND NOT Sim_Clamp_Fail THEN
    Clamp_Closed := TRUE;
END_IF;
IF NOT Clamp_Cylinder THEN
    Clamp_Closed := FALSE;
END_IF;

(* Simulación del robot: tarda 3 segundos en clasificar la pieza *)
Robot_Timer(IN := Robot_Start, PT := T#3S);
IF Robot_Timer.Q AND NOT Sim_Robot_Fail THEN
    Robot_Done := TRUE;
END_IF;

(* Vigilancia del robot: si no termina en 10 segundos, fallo memorizado *)
Robot_Watchdog(IN := Robot_Start, PT := T#10S);
IF Robot_Watchdog.Q THEN
    Robot_Timeout_Latched := TRUE;
    Robot_Done := FALSE;
END_IF;
(* Vigilancia de atasco: si POSITION o RELEASE duran más de 15 segundos,
   algo físico no ha ocurrido y se memoriza el fallo *)
Jam_Timer(IN := (State = STATE_POSITION) OR (State = STATE_RELEASE), PT := T#15S);
IF Jam_Timer.Q THEN
    Jam_Latched := TRUE;
END_IF;
END_PROGRAM
