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

' The level selector's screen

CONST MENU_TOP                  = 6 ' screen row of the first level
CONST MENU_FOOTER               = MENU_TOP + MENU_ROWS + 1 ' between two strips, like the logo

CONST #MENU_TEXT                = $1F00 ' lines which take turns at the bottom. 32 bytes each
CONST MENU_TEXT_COUNT           = 4
CONST MENU_TEXT_FRAMES          = 200

' tile attributes. see PALETTES in menu_to_bas.py
CONST ATTR_SELECTED             = 7 * 2

' the GPU draws the levels. see gpu-menu-page.a99
CONST #MENU_PAGE                = $3B80 ' the GPU code
CONST #MENU_SAVE_DATA           = $3D00
CONST #MENU_FIRST               = $3DA9 ' the low bytes of these
CONST #MENU_SELECTED            = $3DAB
CONST #MENU_LEVELS              = $3DAD
CONST #MENU_DONE                = $3DAF

CONST LOGO_MURPHY_X             = 96
CONST LOGO_MURPHY_Y             = 18

' he gets bored and falls asleep, the same as in a level. see murphy.a99
CONST MURPHY_YAWN               = 10 ' 12 of them, 8 frames each
CONST MURPHY_BORED              = 21 ' the last of those
CONST MURPHY_SLEEP              = 22 ' 3 of them, 64 frames each
CONST #MURPHY_YAWN_TIME         = 2000
CONST #MURPHY_SLEEP_TIME        = 6488
CONST #MURPHY_ASLEEP_TIME       = #MURPHY_SLEEP_TIME + 2 * 64

DIM menuDrawnLevel ' what's on the screen
DIM menuDrawnFirst
DIM menuLine
DIM menuFrames
DIM #menuIdle ' the frame when something was last pressed

menuInit: PROCEDURE
  ' they were loaded behind the loading screen
  IF loadingX THEN GOSUB loadingHide ELSE GOSUB menuPatterns

  IF saveLoaded = 0 THEN
    saveLoaded = 1
    GOSUB saveLoad
    C = saveData(SAVE_SELECTED)
    IF C >= LEVEL_COUNT THEN C = 0 ' it was saved on a computer which has more
    menuLevel = C
    menuFirst = C / MENU_ROWS * MENU_ROWS
    IF menuFirst > MENU_LAST_FIRST THEN menuFirst = MENU_LAST_FIRST
  END IF

  ' the game's tiles around the header's, for the help screen. It doesn't use those ones
  FOR I = 0 TO 11
    #C = I / 4
    #T = menuGaps((I AND 3) * 2)
    #C = #C * $800 + #T * 8
    DMA_INIT(#TILE_CACHE + #C, #C, 32, menuGaps((I AND 3) * 2 + 1))
    GOSUB gpuWait
  NEXT I

  BANKSEL(MENU_BANK)
  DEFINE VRAM PLETTER $1800, 0, menuNamesPletter
  DEFINE VRAM PLETTER #MENU_ATTR, 0, menuAttrsPletter
  DEFINE VRAM PLETTER $2F80, 0, menuPalettePletter
  DEFINE VRAM #MENU_TEXT, 32 * MENU_TEXT_COUNT, menuText
  DEFINE VRAM #MENU_PAGE, VARPTR gpuMenuPageEnd(0) - VARPTR gpuMenuPage(0), gpuMenuPage
  BANKSEL(1)

  DEFINE VRAM #MENU_SAVE_DATA, SAVE_BYTES, VARPTR saveData(0)
  FILL_BUFFER(0)
  DEFINE VRAM #MENU_FIRST - 1, 8, VARPTR rowBuffer(0)
  VPOKE #MENU_LEVELS, LEVEL_COUNT
  GOSUB menuDrawPage
  PRINT AT $700 + 6, <.3>VPEEK(#MENU_DONE), " OF ", LEVEL_COUNT, " COMPLETED"

  ' the strips above and below the logo again, for the footer
  DEFINE VRAM READ $1800, 32, VARPTR rowBuffer(0)
  DEFINE VRAM $1800 + XY(0, MENU_FOOTER - 1), 32, VARPTR rowBuffer(0)
  DEFINE VRAM READ $1800 + XY(0, MENU_TOP - 1), 32, VARPTR rowBuffer(0)
  DEFINE VRAM $1800 + XY(0, MENU_FOOTER + 1), 32, VARPTR rowBuffer(0)
  DEFINE VRAM READ #MENU_ATTR, 32, VARPTR rowBuffer(0)
  DEFINE VRAM #MENU_ATTR + XY(0, MENU_FOOTER - 1), 32, VARPTR rowBuffer(0)
  DEFINE VRAM #MENU_ATTR + XY(0, MENU_FOOTER + 1), 32, VARPTR rowBuffer(0)
  FILL_BUFFER(0)
  DEFINE VRAM #MENU_ATTR + XY(0, MENU_FOOTER), 32, VARPTR rowBuffer(0)

  VPOKE #VDP_SPRITE_ATTR, LOGO_MURPHY_Y - 1
  VPOKE #VDP_SPRITE_ATTR + 1, LOGO_MURPHY_X
  VPOKE #VDP_SPRITE_ATTR + 2, 184
  VPOKE #VDP_SPRITE_ATTR + 3, ATTR_SELECTED ' his colours are in there too
  VPOKE #VDP_SPRITE_ATTR + 4, $D0

  menuLine = 0
  GOSUB menuNextLine
  MURPHY_PATT = $FF ' none yet
  #menuIdle = FRAME
  GOSUB menuMurphy
  GOSUB palFadeLoad
END

' the patterns between the header's and the font's. first one, how many / 4
menuGaps:
  DATA BYTE 0, 8, 116, 3, 160, 15, 240, 4

' the font and our tiles. nothing on the loading screen is where these go
CONST #MENU_UNPACKED            = $2000

menuPatterns: PROCEDURE
  ' the same font in all three planes makes it use the first and last colours
  DEFINE VRAM PLETTER #VDP_PATT_TAB1 + 32 * 8, 64 * 8, fontPattPletter
  DMA_INIT(#VDP_PATT_TAB1 + 32 * 8, #VDP_PATT_TAB2 + 32 * 8, 128, 4)
  GOSUB gpuWait
  DMA_INIT(#VDP_PATT_TAB1 + 32 * 8, #VDP_PATT_TAB3 + 32 * 8, 128, 4)
  GOSUB gpuWait

  BANKSEL(MENU_BANK)
  DEFINE VRAM PLETTER #MENU_UNPACKED, 0, menuPatt0Pletter
  #DESTADDR = #VDP_PATT_TAB1
  GOSUB menuTiles
  DEFINE VRAM PLETTER #MENU_UNPACKED, 0, menuPatt1Pletter
  #DESTADDR = #VDP_PATT_TAB2
  GOSUB menuTiles
  DEFINE VRAM PLETTER #MENU_UNPACKED, 0, menuPatt2Pletter
  #DESTADDR = #VDP_PATT_TAB3
  GOSUB menuTiles
  BANKSEL(1)
END

' put a plane of our tiles where they go. see TILES in menu_to_bas.py
menuTiles: PROCEDURE
  DMA_INIT(#MENU_UNPACKED, #DESTADDR + 96 * 8, 32, 5)
  GOSUB gpuWait
  DMA_INIT(#MENU_UNPACKED + 20 * 8, #DESTADDR + 128 * 8, 64, 4)
  GOSUB gpuWait
  DMA_INIT(#MENU_UNPACKED + 52 * 8, #DESTADDR + 220 * 8, 32, 5)
  GOSUB gpuWait
END

' screen is on. fade it in
menuShow: PROCEDURE
  GOSUB palFadeIn
END

' called for each trip around the selector's loop
menuUpdate: PROCEDURE
  IF g_nav THEN
    IF NAV(NAV_HELP) THEN GOSUB helpScreen
    #menuIdle = FRAME
  END IF
  GOSUB menuMurphy

  IF menuLevel <> menuDrawnLevel OR menuFirst <> menuDrawnFirst THEN GOSUB menuDrawPage

  C = FRAME
  C = C - menuFrames
  IF C >= MENU_TEXT_FRAMES THEN GOSUB menuNextLine
END

menuNextLine: PROCEDURE
  menuFrames = FRAME
  #TITLEADDR = menuLine * 32
  #TITLEADDR = #TITLEADDR + #MENU_TEXT
  DEFINE VRAM READ #TITLEADDR, 32, VARPTR rowBuffer(0)
  DEFINE VRAM $1800 + XY(0, MENU_FOOTER), 32, VARPTR rowBuffer(0)
  menuLine = menuLine + 1
  IF menuLine = MENU_TEXT_COUNT THEN menuLine = 0
END

' Murphy looks around, yawns a few times and then nods off against the logo
menuMurphy: PROCEDURE
  #C = FRAME - #menuIdle
  IF #C >= #MURPHY_ASLEEP_TIME THEN
    #C = #MURPHY_ASLEEP_TIME ' until something wakes him
    #menuIdle = FRAME - #C
  END IF

  IF #C < #MURPHY_YAWN_TIME THEN
    PATT = menuFaces(#C / 256)
  ELSEIF #C >= #MURPHY_SLEEP_TIME THEN
    PATT = (#C - #MURPHY_SLEEP_TIME) / 64 + MURPHY_SLEEP
  ELSE
    PATT = MURPHY_BORED
    FOR I = 0 TO 2
      #T = #C - #menuYawnTimes(I)
      IF #T < 12 * 8 THEN PATT = #T / 8 + MURPHY_YAWN
    NEXT I
  END IF

  IF PATT <> MURPHY_PATT THEN
    MURPHY_PATT = PATT
    GOSUB showMurphy
  END IF
END

menuFaces:
  DATA BYTE 1, 2, 1, 8, 1, 7, 1, 9

#menuYawnTimes:
  DATA #MURPHY_YAWN_TIME, 4000, 6400

' scrolls just enough to show the highlighted level
menuDrawPage: PROCEDURE
  IF menuLevel < menuFirst THEN menuFirst = menuLevel
  IF menuLevel >= menuFirst + MENU_ROWS THEN menuFirst = menuLevel - (MENU_ROWS - 1)
  menuDrawnLevel = menuLevel
  menuDrawnFirst = menuFirst
  VPOKE #MENU_FIRST, menuFirst
  VPOKE #MENU_SELECTED, menuLevel
  VDP_REG($36) = #MENU_PAGE / 256 ' set gpu start address msb
  VDP_REG($37) = #MENU_PAGE ' set gpu start address lsb (triggers)
  GOSUB gpuWait
END
