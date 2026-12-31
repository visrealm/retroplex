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
CONST #HELP_KEYS_POS            = XY(12, 19) ' the keys which pause and quit
CONST #HELP_BUG_POS             = XY(1, 7)
CONST #HELP_SNIK_POS            = XY(1, 11)

CONST HELP_LAST_PAGE            = 2

' two screens side by side, to pan between
CONST #HELP_NAMES               = $2000 ' and $2400
CONST #HELP_ATTRS               = $2800 ' and $2C00
CONST #HELP_PALETTE             = $3B00 ' same as gpu-help-pan.a99
CONST #HELP_PAN_SCREEN          = $3A00 ' the GPU code
CONST #HELP_PAN_PAGE            = $3A02
CONST #HELP_PAN_PARAMS          = $2F08
CONST #HELP_PAN_SPEED           = 8 ' pixels each frame
CONST #HELP_PAGE_SPEED          = 16

DIM helpPage
DIM helpHeld
DIM helpSide ' which of the two we're looking at
DIM #helpPanCode

' where the pages wait. names and attributes, as they are at $1800
#helpPageAddr:
  DATA $EC00, $F400, $A900

' unpack the pages, once. They're all together, but only the first has the rows at the top and
' bottom which are the same on each. So start with that, then change the 18 rows in the middle
CONST #HELP_UNPACKED            = $2000
CONST #HELP_PAGE                = $3000 ' the one being put together

helpLoad: PROCEDURE
  BANKSEL(MENU_BANK)
  DEFINE VRAM PLETTER #HELP_UNPACKED, 0, helpPagesPletter
  BANKSEL(1)

  DMA_INIT(#HELP_UNPACKED, #HELP_PAGE, 128, 6)
  GOSUB gpuWait
  DMA_INIT(#HELP_UNPACKED + 768, #HELP_PAGE + $0400, 128, 6)
  GOSUB gpuWait

  #SRCADDR = #HELP_UNPACKED + 768 * 2
  FOR I = 0 TO HELP_LAST_PAGE
    IF I THEN
      DMA_INIT(#SRCADDR, #HELP_PAGE + XY(0, 3), 64, 9)
      GOSUB gpuWait
      DMA_INIT(#SRCADDR + 576, #HELP_PAGE + $0400 + XY(0, 3), 64, 9)
      GOSUB gpuWait
      #SRCADDR = #SRCADDR + 576 * 2
      VPOKE #HELP_PAGE + XY(20, 1), "1" + I
    END IF
    IF I = HELP_LAST_PAGE THEN
#if COLECOVISION
      VPOKE #HELP_PAGE + #HELP_KEYS_POS, "#"
      VPOKE #HELP_PAGE + #HELP_KEYS_POS + 13, "*"
#endif
#if TWO_BUTTONS
      DEFINE VRAM #HELP_PAGE + XY(1, 20), 27, helpQuitText
#endif
    END IF
    DMA_INIT(#HELP_PAGE, #helpPageAddr(I), 128, 14)
    GOSUB gpuWait
  NEXT I
END

#if TWO_BUTTONS
helpQuitText:
  DATA BYTE "HOLD BOTH FIRES TO QUIT TOO"
#endif

' put helpPage on side C
helpShowPage: PROCEDURE
  #DESTADDR = C
  #DESTADDR = #DESTADDR * 1024 + #HELP_NAMES
  DMA_INIT(#helpPageAddr(helpPage), #DESTADDR, 128, 6)
  GOSUB gpuWait
  DMA_INIT(#helpPageAddr(helpPage) + $0400, #DESTADDR + #HELP_ATTRS - #HELP_NAMES, 128, 6)
  GOSUB gpuWait
END

' pan from #F by #S each frame, using the GPU code at #C. The help screen is on side N, and ends
' up on side E
DEF FN HELP_PAN(#C, #F, #S, N, E) = #SRCADDR = #F : #DESTADDR = #S : I = N : J = E : #helpPanCode = #C : GOSUB helpPanStart

helpPanStart: PROCEDURE
  VPOKE #HELP_PAN_PARAMS, #SRCADDR / 256
  VPOKE #HELP_PAN_PARAMS + 1, #SRCADDR
  VPOKE #HELP_PAN_PARAMS + 2, #DESTADDR / 256
  VPOKE #HELP_PAN_PARAMS + 3, #DESTADDR
  VPOKE #HELP_PAN_PARAMS + 4, #HELP_NAMES / $400 + I
  VPOKE #HELP_PAN_PARAMS + 5, #HELP_NAMES / $400 + J
  VDP_REG($36) = #HELP_PAN_SCREEN / 256 ' set gpu start address msb
  VDP_REG($37) = #helpPanCode ' set gpu start address lsb (triggers)

  WHILE VDP_GPU_STATUS AND $80
    WAIT
    GOSUB animateTiles
  WEND
END

helpScreen: PROCEDURE
  helpPage = 0
  helpSide = 0
  C = 0
  GOSUB helpShowPage
  BANKSEL(1)
  DEFINE VRAM PLETTER #HELP_PALETTE, 0, palettePletter
  DEFINE VRAM #HELP_PAN_SCREEN, VARPTR gpuHelpPanEnd(0) - VARPTR gpuHelpPan(0), gpuHelpPan

  ' slide it up over the level selector
  HELP_PAN(#HELP_PAN_SCREEN, 0, #HELP_PAN_SPEED, 0, 0)

  helpHeld = g_nav
  WHILE TRUE
    WAIT
    GOSUB animateTiles
    IF helpPage = HELP_LAST_PAGE AND (FRAME_CNT AND 7) = 2 THEN GOSUB helpAnimate ' not when the electron is

    GOSUB updateNavInput
    IF helpHeld = NAV_NONE AND g_nav <> NAV_NONE THEN
      IF NAV(NAV_OK OR NAV_CANCEL OR NAV_HELP OR NAV_BOTH) THEN EXIT WHILE

      C = 1 - helpSide
      IF NAV(NAV_RIGHT OR NAV_DOWN) THEN
        helpPage = helpPage + 1
        IF helpPage > HELP_LAST_PAGE THEN helpPage = 0
        GOSUB helpShowPage
        HELP_PAN(#HELP_PAN_PAGE, 0, #HELP_PAGE_SPEED, helpSide, 1 - helpSide)
      ELSE
        IF helpPage = 0 THEN helpPage = HELP_LAST_PAGE + 1
        helpPage = helpPage - 1
        GOSUB helpShowPage
        HELP_PAN(#HELP_PAN_PAGE, 256, 0 - #HELP_PAGE_SPEED, 1 - helpSide, 1 - helpSide)
      END IF
      helpSide = 1 - helpSide
    END IF
    helpHeld = g_nav
  WEND

  ' and back down
  HELP_PAN(#HELP_PAN_SCREEN, 192, 0 - #HELP_PAN_SPEED, helpSide, helpSide)
  GOSUB waitForRelease
END

' the snik snak spins and the bug sparks. The rest are animated by their patterns
helpAnimate: PROCEDURE
  I = FRAME_CNT / 8
  #DESTADDR = helpSide
  #DESTADDR = #DESTADDR * 1024 + #HELP_NAMES

  C = (I AND 7) * 6
  DEFINE VRAM #DESTADDR + #HELP_SNIK_POS, 2, VARPTR helpSnikFrames(C)
  DEFINE VRAM #DESTADDR + #HELP_SNIK_POS + 32, 2, VARPTR helpSnikFrames(C + 2)
  DEFINE VRAM #DESTADDR + #HELP_ATTRS - #HELP_NAMES + #HELP_SNIK_POS, 2, VARPTR helpSnikFrames(C + 4)
  DEFINE VRAM #DESTADDR + #HELP_ATTRS - #HELP_NAMES + #HELP_SNIK_POS + 32, 2, VARPTR helpSnikFrames(C + 4)

  ' it's quiet for as long as it sparks
  IF I > 13 THEN I = 13
  C = helpBugFrames(I)
  VPOKE #DESTADDR + #HELP_BUG_POS, C
  VPOKE #DESTADDR + #HELP_BUG_POS + 1, C + 2
  VPOKE #DESTADDR + #HELP_BUG_POS + 32, C + 1
  VPOKE #DESTADDR + #HELP_BUG_POS + 33, C + 3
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
