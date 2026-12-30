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
CONST MAXPAGE                   = (LEVEL_COUNT - 1) / MENU_ROWS
CONST #VDP_TITLES               = $3000

levelSelect: PROCEDURE


  ' generate list
  ' to get level names, ...
  BANKSEL(levelsdatBanks(0))
  DEFINE VRAM PLETTER #VDP_TITLES, 0, levelTitlesPletter
  BANKSEL(1)

  GOSUB menuInit
  GOSUB renderLevelPage

  VDP_ENABLE_INT
  GOSUB soundSelector
  GOSUB menuShow
  GOSUB waitForRelease

  ' SCR_IDX and PAGE persist, so we come back to the level we just played
  WHILE $FF
    WAIT
    GOSUB updateNavInput

    IF NAV(NAV_DOWN) THEN
      IF SCR_IDX = MENU_ROWS - 1 THEN
        GOSUB nextPage
        IF PAGE = MAXPAGE THEN SCR_IDX =((LEVEL_COUNT - 1) % MENU_ROWS)
      ELSE
        IF PAGE < MAXPAGE OR SCR_IDX <((LEVEL_COUNT - 1) % MENU_ROWS) THEN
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
      GOSUB confirmFire
      IF NAV(NAV_OK) THEN EXIT WHILE
    END IF

    GOSUB menuUpdate

    ' The debounce is for the direction keys, which repeat while held. Only after one
    ' we've acted on. A tap which begins and ends in here is lost. Enter is a
    ' single-frame pulse, so we need to test it in here too.
    IF g_nav THEN
      FOR I = 0 TO 4
        WAIT
        GOSUB updateNavInput
        IF NAV(NAV_OK) THEN EXIT FOR
        IF g_nav = NAV_NONE THEN EXIT FOR
      NEXT I
    END IF

    ' g_nav still holds whatever broke the loop above, so the press survives.
    IF NAV(NAV_OK) THEN
      GOSUB confirmFire
      IF NAV(NAV_OK) THEN EXIT WHILE
    END IF
  WEND

  LEVEL = PAGE * MENU_ROWS + SCR_IDX + 1
  GOSUB levelTitleAddr
  DEFINE VRAM READ #TITLEADDR, 23, VARPTR rowBuffer(0)


END

' LEVEL is 1-based, so it is also the zero-based index of the level after it
selectNextLevel: PROCEDURE
  IF LEVEL < LEVEL_COUNT THEN
    PAGE = LEVEL / MENU_ROWS
    SCR_IDX = LEVEL % MENU_ROWS
  END IF
END

' where the title of LEVEL is
levelTitleAddr: PROCEDURE
  #TITLEADDR = LEVEL - 1
  #TITLEADDR = #TITLEADDR * 23 + #VDP_TITLES + 1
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
