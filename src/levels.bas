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
menuLevel = 0 ' highlighted level, from 0
menuFirst = 0 ' the one on the top row
CONST MENU_ROW_DELAY            = 5 ' frames before a held key repeats
CONST MENU_PAGE_DELAY           = 20
CONST #VDP_TITLES               = $3000

DIM menuDelay

levelSelect: PROCEDURE


  ' generate list
  ' to get level names, ...
  BANKSEL(levelsdatBanks(0))
  DEFINE VRAM PLETTER #VDP_TITLES, 0, levelTitlesPletter
  BANKSEL(1)

  GOSUB menuInit

  VDP_ENABLE_INT
  GOSUB soundSelector
  GOSUB menuShow
  GOSUB waitForRelease

levelSelectLoop:
  ' menuLevel and menuFirst persist, so we come back to the level we just played
  WHILE $FF
    WAIT
    GOSUB updateNavInput

    ' menuDrawPage scrolls when these leave the page
    IF NAV(NAV_DOWN) THEN
      IF menuLevel < LEVEL_COUNT - 1 THEN menuLevel = menuLevel + 1
    END IF

    IF NAV(NAV_UP) THEN
      IF menuLevel > 0 THEN menuLevel = menuLevel - 1
    END IF

    IF NAV(NAV_RIGHT) THEN
      menuFirst = menuFirst + MENU_ROWS
      IF menuFirst > MENU_LAST_FIRST THEN menuFirst = MENU_LAST_FIRST
      menuLevel = menuFirst
    END IF

    IF NAV(NAV_LEFT) THEN
      IF menuFirst < MENU_ROWS THEN menuFirst = MENU_ROWS
      menuFirst = menuFirst - MENU_ROWS
      menuLevel = menuFirst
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
      menuDelay = MENU_ROW_DELAY
      IF NAV(NAV_LEFT) OR NAV(NAV_RIGHT) THEN menuDelay = MENU_PAGE_DELAY
      FOR I = 1 TO menuDelay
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

  LEVEL = menuLevel + 1
#if NABU
  GOSUB levelFetch
  IF g_currentBank = 0 THEN
    PRINT AT XY(0, MENU_FOOTER), "  CAN'T LOAD LEVEL. TRY AGAIN   "
    menuFrames = FRAME
    GOSUB waitForRelease
    GOTO levelSelectLoop
  END IF
#endif
  GOSUB levelTitleAddr
  DEFINE VRAM READ #TITLEADDR, 23, VARPTR rowBuffer(0)


END

#if NABU
' find the levels which aren't built in
levelsOpen: PROCEDURE
  levelCount = BUILT_IN_LEVELS
  GOSUB bankFileOpen
  IF bankFileStatus = BANK_FILE_OPEN THEN levelCount = ALL_LEVELS
END

' get LEVEL into bankData, unless it's built in. g_currentBank = 0 if we can't
levelFetch: PROCEDURE
  g_currentBank = 1
  IF LEVEL <= BUILT_IN_LEVELS THEN RETURN
  BANKSEL(LEVEL)
  IF g_currentBank = 0 THEN
    GOSUB bankFileOpen
    BANKSEL(LEVEL)
  END IF
END
#endif

' LEVEL is 1-based, so it is also the zero-based index of the level after it
selectNextLevel: PROCEDURE
  IF LEVEL < LEVEL_COUNT THEN menuLevel = LEVEL
END

' where the title of LEVEL is
levelTitleAddr: PROCEDURE
  #TITLEADDR = LEVEL - 1
  #TITLEADDR = #TITLEADDR * 23 + #VDP_TITLES + 1
END

include "gen/pletter/font.pletter.bas"
