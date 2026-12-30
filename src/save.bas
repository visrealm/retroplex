'
' Project: retroplex
'
' RetroPLEX - A Supaplex clone for retro computers
'
' Copyright (c) 2026 Troy Schrapel
'
' This code is licensed under the MIT license
'
' https://github.com/visrealm/retroplex
'

' Best times, kept in the PICO9918's flash. A block there is 256 bytes, which it finds
' using the GUID. We get the last 220 bytes

CONST #SAVE_ADDR                = $1F00
CONST SAVE_HEADER_BYTES         = 36
CONST #SAVE_VERSION             = #SAVE_ADDR + SAVE_HEADER_BYTES ' 0 if there is nothing there yet
CONST #SAVE_DATA                = #SAVE_VERSION + 1
CONST SAVE_CURRENT_VERSION      = 1

' 12 bits for each level's best time in seconds. 0 = not finished yet
CONST SAVE_HIGH                 = 111 ' the high 4 bits, for two levels in each byte
CONST SAVE_SELECTED             = SAVE_HIGH + 56 ' where the level selector is up to
CONST SAVE_BYTES                = SAVE_SELECTED + 1
CONST #MAX_TIME                 = 4095

DIM saveData(SAVE_BYTES)
DIM saveLoaded

' -----------------------------------------------------------------------------
' read our block into vram. needs interrupts off and the gpu stopped
' -----------------------------------------------------------------------------
saveRead: PROCEDURE
    DEFINE VRAM #SAVE_ADDR, SAVE_HEADER_BYTES + 1, saveHeader
    VDP_REG(63) = #SAVE_ADDR / 256
    GOSUB gpuWait ' it's the same status bit
  END

saveLoad: PROCEDURE
    GOSUB saveRead
    IF VPEEK(#SAVE_VERSION) = SAVE_CURRENT_VERSION THEN
      DEFINE VRAM READ #SAVE_DATA, SAVE_BYTES, VARPTR saveData(0)
    END IF
  END

saveStore: PROCEDURE
    saveChanged = 0
    GOSUB saveRead ' finds which block to use
    VPOKE #SAVE_VERSION, SAVE_CURRENT_VERSION
    DEFINE VRAM #SAVE_DATA, SAVE_BYTES, VARPTR saveData(0)
    VDP_REG(63) = #SAVE_ADDR / 256 + $80
    GOSUB gpuWait
  END

' -----------------------------------------------------------------------------
' LEVEL's best time in #BEST
' -----------------------------------------------------------------------------
getBestTime: PROCEDURE
    A = SAVE_HIGH +(LEVEL - 1) / 2
    B = saveData(A)
    IF LEVEL AND 1 THEN B = B AND 15 ELSE B = B / 16
    #BEST = B
    #BEST = #BEST * 256 + saveData(LEVEL - 1)
  END

' -----------------------------------------------------------------------------
' LEVEL has been finished
' -----------------------------------------------------------------------------
levelFinished: PROCEDURE
    #TIME = VPEEK(#VDP_LEVEL_SECONDS)
    #TIME = #TIME * 256 + VPEEK(#VDP_LEVEL_SECONDS + 1)
    IF #TIME = 0 THEN #TIME = 1
    IF #TIME > #MAX_TIME THEN #TIME = #MAX_TIME

    GOSUB getBestTime
    IF #BEST = 0 OR #TIME < #BEST THEN
      saveChanged = 1
      saveData(LEVEL - 1) = #TIME
      B = #TIME / 256
      IF LEVEL AND 1 THEN
        saveData(A) =(saveData(A) AND $F0) + B
      ELSE
        saveData(A) =(saveData(A) AND $0F) + B * 16
      END IF
    END IF

    GOSUB selectNextLevel
    saveData(SAVE_SELECTED) = PAGE * MENU_ROWS + SCR_IDX
  END

saveHeader:
  DATA BYTE $FF, $FF, $FF, $FF ' block id (unknown)
  DATA BYTE $03, $AE, $0D, $A5, $1F, $DE, $46, $A8, $99, $1A, $1F, $BE, $EC, $BE, $69, $05 ' GUID
  DATA BYTE "RetroPLEX       "
  DATA BYTE 0 ' version
