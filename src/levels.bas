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

LEVEL = 1
PAGE = 0
CONST MAXPAGE                   = (LEVEL_COUNT - 1) / 24

levelSelect: PROCEDURE


  ' generate list
  ' to get level names, ...
  BANKSEL(levelsdatBanks(0))
  DEFINE VRAM PLETTER $2800, 0, levelTitlesPletter
  BANKSEL(1)

  GOSUB renderLevelPage

  IF musicStarted = 0 THEN
    musicStarted = 1
    GOSUB musicPlay
  END IF

  VDP_ENABLE_INT
  GOSUB soundSelector

  ' SCR_IDX and PAGE persist, so we come back to the level we just played
  WHILE $FF
    WAIT
    GOSUB updateNavInput

    IF NAV(NAV_DOWN) THEN
      IF SCR_IDX = 23 THEN
        GOSUB nextPage
        IF PAGE = MAXPAGE THEN SCR_IDX =((LEVEL_COUNT - 1) % 24)
      ELSE
        IF PAGE < MAXPAGE OR SCR_IDX <((LEVEL_COUNT - 1) % 24) THEN
          SCR_IDX = SCR_IDX + 1
        END IF
      END IF
    END IF

    IF NAV(NAV_UP) THEN
      IF SCR_IDX = 0 THEN
        GOSUB prevPage
      ELSE
        SCR_IDX = SCR_IDX - 1
      END IF
    END IF

    IF NAV(NAV_RIGHT) THEN
      GOSUB nextPage
      SCR_IDX = 0
    END IF

    IF NAV(NAV_LEFT) THEN
      GOSUB prevPage
      SCR_IDX = 0
    END IF

    IF NAV(NAV_OK) THEN
      EXIT WHILE
    END IF

    PRINT AT XY(0, SCR_IDX - 1), " "
    PRINT AT XY(0, SCR_IDX + 1), " "
    PRINT AT XY(31, SCR_IDX - 1), " "
    PRINT AT XY(31, SCR_IDX + 1), " "
    PRINT AT XY(0, SCR_IDX), ">"
    PRINT AT XY(31, SCR_IDX), "<"

    ' The debounce is for the direction keys, which repeat while held. Enter is a
    ' single-frame pulse, so testing it only at the top of the loop drops it on
    ' whichever of these frames it lands in.
    FOR I = 0 TO 4
      WAIT
      GOSUB updateNavInput
      IF NAV(NAV_OK) THEN EXIT FOR
      IF g_nav = NAV_NONE THEN EXIT FOR
    NEXT I

    ' g_nav still holds whatever broke the loop above, so the press survives.
    IF NAV(NAV_OK) THEN EXIT WHILE
  WEND

  LEVEL =(PAGE * 24) + SCR_IDX + 1
  #TITLEADDR = $2800 + 1 +((LEVEL - 1) * 23)
  DEFINE VRAM READ #TITLEADDR, 23, VARPTR rowBuffer(0)


END

' LEVEL is 1-based, so it is also the zero-based index of the level after it
selectNextLevel: PROCEDURE
  IF LEVEL < LEVEL_COUNT THEN
    PAGE = LEVEL / 24
    SCR_IDX = LEVEL % 24
  END IF
END

renderLevelPage: PROCEDURE
  LMIN = PAGE * 24 + 1
  LMAX =(PAGE + 1) * 24
  IF LMAX > LEVEL_COUNT THEN LMAX = LEVEL_COUNT

  #TITLEADDR = $2800 + 1 +((LMIN - 1) * 23)
  FILL_BUFFER(" ")
  FOR Y = 0 TO 23
    DEFINE VRAM $1800 + XY(0, Y), 32, VARPTR rowBuffer(0)
  NEXT Y

  I = 0
  FOR LEVEL = LMIN TO LMAX
    DEFINE VRAM READ #TITLEADDR, 23, VARPTR rowBuffer(0)
    PRINT AT XY(2, I), <3> LEVEL
    DEFINE VRAM $1800 + XY(7, I), 23, VARPTR rowBuffer(0)
    #TITLEADDR = #TITLEADDR + 23
    I = I + 1
  NEXT LEVEL
END

prevPage: PROCEDURE
  IF PAGE > 0 THEN
    PAGE = PAGE - 1
    GOSUB renderLevelPage
  END IF
END

nextPage: PROCEDURE
  IF PAGE < MAXPAGE THEN
    PAGE = PAGE + 1
    GOSUB renderLevelPage
  END IF
END

include "gen/pletter/font.pletter.bas"
