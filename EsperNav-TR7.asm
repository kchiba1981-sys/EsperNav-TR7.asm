; === EsperNav-TR7: Boot & Safety ===
START:
    CLI                         ; 例外時の整合確保
    XOR AX, AX
    XOR BX, BX
    MOV AX, 0x0001              ; MagnoDrive core ready
    MOV BX, 0x0007              ; TESLIa vectors preset
    CALL INIT_AI_CONTROL
    CALL LOAD_OMOINANE_OS
    CALL INIT_PID_GAINS         ; エネルギ制御ゲイン調整
    CALL ARM_WATCHDOG           ; ウォッチドッグ起動
    CALL SHIELD_PRECHARGE       ; 低出力で先点灯

; === Destination Setup ===
    LEA SI, [CURRENT_POS]
    LEA DI, [TRAPPIST1_COORD]
    CALL LOAD_NAV_CONSTANTS
    MOV CX, MAX_WARP_ITERS      ; タイムアウト用カウンタ

; === Warp Navigation Loop ===
LOOP_WARP:
    CALL CALC_JUMP_VECTOR       ; uses SI, DI
    CALL ENGAGE_WARP_FIELD      ; needs shield precharged
    CALL UPDATE_POSITION        ; refresh CURRENT_POS
    CALL DISTANCE_NORM          ; -> AX = ||x-x*|| * 1e6
    CMP AX, EPSILON_TOL         ; 到着判定
    JBE ARRIVED
    DEC CX
    JZ  FAIL_TIMEOUT
    CALL HEALTH_CHECK           ; 振動/過電流など
    JNZ FAIL_ANOMALY
    JMP LOOP_WARP

ARRIVED:
; === Energy Management ===
    CALL EXTRACT_VACUUM_ENERGY  ; -> BX = Evac
    CALL SAFE_ADD_AX_BX         ; 飽和加算: AX = AX (+) BX
    CALL BALANCE_ENERGY_FLOW    ; PID安定化

; === Defense & Monitoring ===
    CALL ACTIVATE_DISTORTION
    CALL MONITOR_GRAVITY_WAVES

; === Finalization ===
    CALL INIT_CREW_SUPPORT
    CALL LOG_PUBLIC_DOMAIN
    STI
    HLT

FAIL_TIMEOUT:
    MOV DX, ERR_TIMEOUT
    JMP SAFE_MODE

FAIL_ANOMALY:
    MOV DX, ERR_ANOMALY
    JMP SAFE_MODE

SAFE_MODE:
    CALL DISENGAGE_WARP_FIELD
    CALL SHIELD_HOLD_MIN
    CALL BEACON_BROADCAST       ; 救難/自律復帰
    CALL LOG_FAILSTATE
    STI
    HLT
