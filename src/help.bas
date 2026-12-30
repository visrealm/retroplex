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

' The help screen. Opens from the level selector and comes back to it. The layout is in
' res/help.txt

' all on the last page
CONST #HELP_KEY_POS             = XY(22, 19) ' the key which gives up
CONST #HELP_BUG_POS             = XY(1, 7)
CONST #HELP_SNIK_POS            = XY(1, 11)

CONST HELP_LAST_PAGE            = 2

#if COLECOVISION
  CONST HELP_KEY                = "*"
#else
  CONST HELP_KEY                = "Q"
#endif

DIM helpPage
DIM helpHeld

' where the pages wait. names and attributes, as they are at $1800
#helpPageAddr:
  DATA $EC00, $F400, $A900

' unpack the pages, once. They're all together, but only the first has the rows at the top and
' bottom which are the same on each. So start with that, then change the 18 rows in the middle
CONST #HELP_UNPACKED            = $2000

helpLoad: PROCEDURE
  BANKSEL(MENU_BANK)
  DEFINE VRAM PLETTER #HELP_UNPACKED, 0, helpPagesPletter
  BANKSEL(1)

  DMA_INIT(#HELP_UNPACKED, $1800, 128, 6)
  GOSUB gpuWait
  DMA_INIT(#HELP_UNPACKED + 768, #MENU_ATTR, 128, 6)
  GOSUB gpuWait

  #SRCADDR = #HELP_UNPACKED + 768 * 2
  FOR I = 0 TO HELP_LAST_PAGE
    IF I THEN
      DMA_INIT(#SRCADDR, $1800 + XY(0, 3), 64, 9)
      GOSUB gpuWait
      DMA_INIT(#SRCADDR + 576, #MENU_ATTR + XY(0, 3), 64, 9)
      GOSUB gpuWait
      #SRCADDR = #SRCADDR + 576 * 2
      VPOKE $1800 + XY(20, 1), "1" + I
    END IF
    IF I = HELP_LAST_PAGE THEN VPOKE $1800 + #HELP_KEY_POS, HELP_KEY
    DMA_INIT($1800, #helpPageAddr(I), 128, 14)
    GOSUB gpuWait
  NEXT I
END

helpScreen: PROCEDURE
  GOSUB palFadeOut
  GOSUB gpuWait

  ' put the menu aside, patterns and all, where the game's GPU code goes
  DMA_INIT($0000, #GPU_START_ADDR, 128, 64)
  GOSUB gpuWait

  ' every tile, except for where the menu has the font (32 to 95 in all three planes)
  DMA_INIT(#TILE_CACHE, $0000, 128, 2)
  GOSUB gpuWait
  DMA_INIT(#TILE_CACHE + $0300, $0300, 128, 12)
  GOSUB gpuWait
  DMA_INIT(#TILE_CACHE + $0B00, $0B00, 128, 12)
  GOSUB gpuWait
  DMA_INIT(#TILE_CACHE + $1300, $1300, 128, 10)
  GOSUB gpuWait
  DMA_INIT(#helpPageAddr(0), $1800, 128, 14)
  GOSUB gpuWait

  VPOKE #VDP_SPRITE_ATTR, $D0
  DEFINE VRAM PLETTER $2F80, 0, palettePletter
  GOSUB palFadeLoad
  GOSUB palFadeIn

  helpPage = 0
  helpHeld = g_nav
  WHILE TRUE
    WAIT
    GOSUB animateTiles
    IF helpPage = HELP_LAST_PAGE AND (FRAME_CNT AND 7) = 2 THEN GOSUB helpAnimate ' not when the electron is

    GOSUB updateNavInput
    IF helpHeld = NAV_NONE AND g_nav <> NAV_NONE THEN
      IF NAV(NAV_OK OR NAV_CANCEL OR NAV_HELP) THEN EXIT WHILE

      IF NAV(NAV_RIGHT OR NAV_DOWN) THEN
        helpPage = helpPage + 1
        IF helpPage > HELP_LAST_PAGE THEN helpPage = 0
      ELSEIF helpPage = 0 THEN
        helpPage = HELP_LAST_PAGE
      ELSE
        helpPage = helpPage - 1
      END IF
      DMA_INIT(#helpPageAddr(helpPage), $1800, 128, 14)
    END IF
    helpHeld = g_nav
  WEND

  GOSUB palFadeOut
  GOSUB gpuWait
  DMA_INIT(#GPU_START_ADDR, $0000, 128, 64)
  GOSUB gpuWait

  VPOKE #VDP_SPRITE_ATTR, LOGO_MURPHY_Y - 1
  BANKSEL(MENU_BANK)
  DEFINE VRAM PLETTER $2F80, 0, menuPalettePletter
  BANKSEL(1)
  GOSUB palFadeLoad
  GOSUB palFadeIn
  GOSUB waitForRelease
END

' the snik snak spins and the bug sparks. The rest are animated by their patterns
helpAnimate: PROCEDURE
  I = FRAME_CNT / 8

  C = (I AND 7) * 6
  DEFINE VRAM $1800 + #HELP_SNIK_POS, 2, VARPTR helpSnikFrames(C)
  DEFINE VRAM $1800 + #HELP_SNIK_POS + 32, 2, VARPTR helpSnikFrames(C + 2)
  DEFINE VRAM #MENU_ATTR + #HELP_SNIK_POS, 2, VARPTR helpSnikFrames(C + 4)
  DEFINE VRAM #MENU_ATTR + #HELP_SNIK_POS + 32, 2, VARPTR helpSnikFrames(C + 4)

  ' it's quiet for as long as it sparks
  IF I > 13 THEN I = 13
  C = helpBugFrames(I)
  VPOKE $1800 + #HELP_BUG_POS, C
  VPOKE $1800 + #HELP_BUG_POS + 1, C + 2
  VPOKE $1800 + #HELP_BUG_POS + 32, C + 1
  VPOKE $1800 + #HELP_BUG_POS + 33, C + 3
END

' the same as BUG_ANIM in bug.a99, which ends with plain base
helpBugFrames:
  DATA BYTE 172, 164, 168, 176, 180, 176, 168, 176, 180, 176, 168, 164, 172, 8

' tiles 43 to 50 in tilemap.bas: two names, the two below, then attributes for either row
helpSnikFrames:
  DATA BYTE $D4, $D6, $D5, $D7, $00, $00
  DATA BYTE $D8, $DA, $D9, $DB, $00, $00
  DATA BYTE $D0, $D2, $D1, $D3, $00, $00
  DATA BYTE $D9, $DB, $D8, $DA, $20, $20
  DATA BYTE $D5, $D7, $D4, $D6, $20, $20
  DATA BYTE $DB, $D9, $DA, $D8, $60, $60
  DATA BYTE $D2, $D0, $D3, $D1, $40, $40
  DATA BYTE $DA, $D8, $DB, $D9, $40, $40
