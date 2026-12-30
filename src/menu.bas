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

CONST #MENU_ATTR                = $1C00 ' a palette for each position on the screen
CONST #MENU_TEXT                = $1F00 ' lines which take turns at the bottom. 32 bytes each
CONST MENU_TEXT_COUNT           = 4
CONST MENU_TEXT_FRAMES          = 200

' tile attributes. see PALETTES in menu_to_bas.py
CONST ATTR_FINISHED             = 3 * 2
CONST ATTR_EVEN_ROW             = 2 * 2 ' add these to
CONST ATTR_UNFINISHED           = 1 * 2 ' ATTR_FINISHED
CONST ATTR_SELECTED             = 7 * 2

CONST LOGO_MURPHY_X             = 96
CONST LOGO_MURPHY_Y             = 18

' he gets bored and falls asleep, the same as in a level. see murphy.a99
CONST MURPHY_YAWN               = 10 ' 12 of them, 8 frames each
CONST MURPHY_BORED              = 21 ' the last of those
CONST MURPHY_SLEEP              = 22 ' 3 of them, 64 frames each
CONST #MURPHY_YAWN_TIME         = 2000
CONST #MURPHY_SLEEP_TIME        = 6488
CONST #MURPHY_ASLEEP_TIME       = #MURPHY_SLEEP_TIME + 2 * 64

DIM menuSelected ' highlighted row
DIM menuLine
DIM menuFrames
DIM #menuIdle ' the frame when something was last pressed

menuInit: PROCEDURE
  VDP_REG(3) = (#MENU_ATTR - $800) / $40 ' the VDP adds the name table's $0C00 bits
  VDP_REG(29) = $02 ' 2K ECM pages
  VDP_REG(49) = $33 ' ECM3 Tiles and Sprites
  VDP_REG(50) = $02 ' Position-based attributes

  IF saveLoaded = 0 THEN
    saveLoaded = 1
    GOSUB saveLoad
    C = saveData(SAVE_SELECTED)
    IF C >= LEVEL_COUNT THEN C = 0 ' it was saved on a computer which has more
    PAGE = C / MENU_ROWS
    SCR_IDX = C % MENU_ROWS
  END IF

  ' all of the game's tiles, for the help screen. Ours go over the ones it doesn't use
  DMA_INIT(#TILE_CACHE, $0000, 128, 48)
  GOSUB gpuWait

  ' the same font in all three planes makes it use the first and last colours
  DEFINE VRAM PLETTER #VDP_PATT_TAB1 + 32 * 8, 64 * 8, fontPattPletter
  DMA_INIT(#VDP_PATT_TAB1 + 32 * 8, #VDP_PATT_TAB2 + 32 * 8, 128, 4)
  GOSUB gpuWait
  DMA_INIT(#VDP_PATT_TAB1 + 32 * 8, #VDP_PATT_TAB3 + 32 * 8, 128, 4)
  GOSUB gpuWait

  BANKSEL(MENU_BANK)
  DEFINE VRAM PLETTER $1800, 0, menuPatt0Pletter
  #DESTADDR = #VDP_PATT_TAB1
  GOSUB menuTiles
  DEFINE VRAM PLETTER $1800, 0, menuPatt1Pletter
  #DESTADDR = #VDP_PATT_TAB2
  GOSUB menuTiles
  DEFINE VRAM PLETTER $1800, 0, menuPatt2Pletter
  #DESTADDR = #VDP_PATT_TAB3
  GOSUB menuTiles
  DEFINE VRAM PLETTER $1800, 0, menuNamesPletter
  DEFINE VRAM PLETTER #MENU_ATTR, 0, menuAttrsPletter
  DEFINE VRAM PLETTER $2F80, 0, menuPalettePletter
  DEFINE VRAM #MENU_TEXT, 32 * MENU_TEXT_COUNT, menuText
  BANKSEL(1)

  ' how many have been finished?
  C = 0
  FOR LEVEL = 1 TO LEVEL_COUNT
    GOSUB getBestTime
    IF #BEST THEN C = C + 1
  NEXT LEVEL
  PRINT AT $700 + 8, <.3>C, " OF ", LEVEL_COUNT, " DONE"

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

' put a plane of our tiles where they go. see TILES in menu_to_bas.py
menuTiles: PROCEDURE
  DMA_INIT($1800, #DESTADDR + 96 * 8, 32, 5)
  GOSUB gpuWait
  DMA_INIT($1800 + 20 * 8, #DESTADDR + 128 * 8, 64, 4)
  GOSUB gpuWait
  DMA_INIT($1800 + 52 * 8, #DESTADDR + 220 * 8, 32, 5)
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

  IF SCR_IDX <> menuSelected THEN
    I = menuSelected
    menuSelected = SCR_IDX
    GOSUB menuRowAttr
    I = SCR_IDX
    GOSUB menuRowAttr
  END IF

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

renderLevelPage: PROCEDURE
  menuSelected = SCR_IDX
  FOR I = 0 TO MENU_ROWS - 1
    FILL_BUFFER(" ")
    LEVEL = PAGE * MENU_ROWS + I + 1
    IF LEVEL <= LEVEL_COUNT THEN
      GOSUB levelTitleAddr
      DEFINE VRAM READ #TITLEADDR, 23, VARPTR rowBuffer(4)
    END IF
    #TITLEADDR = I
    #TITLEADDR = #TITLEADDR * 32 + MENU_TOP * 32
    DEFINE VRAM $1800 + #TITLEADDR, 32, VARPTR rowBuffer(0)
    IF LEVEL <= LEVEL_COUNT THEN
      PRINT AT #TITLEADDR, <3>LEVEL
      GOSUB getBestTime
      IF #BEST THEN
        PRINT AT #TITLEADDR + 27, <.2>#BEST / 60, ":", <2>#BEST % 60
      ELSE
        PRINT AT #TITLEADDR + 28, "-:--"
      END IF
    END IF
    GOSUB menuRowAttr
  NEXT I
END

' colour row I
menuRowAttr: PROCEDURE
  LEVEL = PAGE * MENU_ROWS + I + 1
  CH = ATTR_FINISHED
  IF LEVEL <= LEVEL_COUNT THEN
    GOSUB getBestTime
    IF #BEST = 0 THEN CH = CH + ATTR_UNFINISHED
  END IF
  IF I AND 1 THEN CH = CH + ATTR_EVEN_ROW
  IF I = menuSelected THEN CH = ATTR_SELECTED
  GOSUB fillBuffer
  #TITLEADDR = I
  #TITLEADDR = #TITLEADDR * 32 + #MENU_ATTR + MENU_TOP * 32
  DEFINE VRAM #TITLEADDR, 32, VARPTR rowBuffer(0)
END
