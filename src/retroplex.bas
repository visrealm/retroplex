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

include "platform.bas"

' ==========================================
' ENTRY POINT
' ------------------------------------------
GOTO main

CONST FALSE                     = 0
CONST TRUE                      = -1

CONST CVBASIC_DIRECT_SPRITES    = 1

CONST #GPU_STAGING_ADDR         = $1800
CONST #BITMAP_ADDR              = $1800
CONST #BITMAP_FONT_ADDR         = $1E00
CONST #TILE_MAPPING_ADDR        = $2300
CONST #TILE_MAP_ADV_ADDR        = $2B00
CONST #LEVEL_STAGING_ADDR       = $1800 ' Temporary staging for 1-byte level data
CONST #MENU_ATTR                = $1C00 ' a palette for each position on the screen
CONST #SLURP_ADDR               = $A000 ' Frames of things being slurped
CONST #TILE_CACHE               = $D400 ' The patterns for $0000 to $17FF
CONST #LEVEL_WORKING_ADDR       = $9000 ' GPU expands to 2-byte tiles here

CONST #BMP_X                    = $2F06
CONST #BMP_Y                    = $2F07
CONST #BMP_TEXT_ADDR            = $2F08
CONST #BMP_TEXT_LEN             = $2F0A
CONST #BMP_TEXT_COLOR           = $2F0B
CONST #VDP_TIME_TEXT            = $2F0C ' 8 bytes   dirty|hh|mm|ss

CONST #VDP_USER_INPUT           = $2F10
CONST #VDP_MURPHY_PATT          = $2F12 ' which of Murphy's patterns the GPU wants
CONST #VDP_LEVEL_COMPLETE       = $2F16 ' set by the GPU when Murphy uses the exit
CONST #VDP_LEVEL_SECONDS        = $2F1A ' 2 bytes. how long the level has taken
CONST #VDP_TERMINAL_USED        = $2F1C
CONST #VDP_SFX                  = $2F18 ' set by the GPU to play a sound effect

CONST #GPU_START_ADDR           = $B400 ' 8K, up to the tile cache
CONST #GPU_LOAD_LEVEL           = #GPU_START_ADDR
CONST #GPU_UPDATE_SCROLL        = #GPU_START_ADDR + 4
CONST #GPU_RENDER_TEXT          = #GPU_START_ADDR + 8

' ==========================================
' INCLUDES
' ------------------------------------------
include "banksel.bas"
include "vdp-utils.bas"
include "vdp-dma.bas"
include "input.bas"

ON FRAME GOSUB frameUpdate

DIM tilesLoaded
DIM loadingX ' where Murphy is on the loading screen, or 0 if we're not loading

' frames between the lines on the terminals' screens, less one. fast once one has been used
CONST TERMINAL_SLOW             = $1F
CONST TERMINAL_FAST             = $07 ' never on the same frame as the electrons
DIM terminalRate
DIM terminalFrame

DIM saveChanged ' there is a new best time to save

main: PROCEDURE
  vdpR1Flags = $02
  GOSUB inputInit

  ' what are we working with?
  GOSUB vdpDetect

  VDP_REG(7) = defaultReg(7)
  VDP_REG(0) = defaultReg(0) ' VDP_REG() doesn't accept variables, so...
  VDP_REG(1) = defaultReg(1) OR vdpR1Flags  
  VDP_REG(2) = $1800 / $400
  VDP_REG(3) = $2000 / $40
  VDP_REG(4) = defaultReg(4)
  VDP_REG(5) = defaultReg(5)
  VDP_REG(6) = defaultReg(6)

  VPOKE $2700, $D0

  FILL_BUFFER($f0)
  DEFINE VRAM $2000, 32, VARPTR rowBuffer(0)

  ' Check for PICO9918
  IF isPICO9918 = FALSE THEN
    GOSUB showFont
    PRINT AT XY(8, 10), "PICO9918 REQUIRED"
    WHILE TRUE
    WEND
  END IF

  ' Check PICO9918 firmware version (need >= 1.1.0)
  VDP_REG(58) = 2 ' config index 2 = major/minor version
  VDP_REG(15) = 12 ' select status register 12
  fwVersion = VDP_STATUS ' read major/minor version
  VDP_REG(15) = 0 ' restore status register 0
  IF fwVersion < $11 THEN
    GOSUB showFont
    PRINT AT XY(9, 8), "PICO9918 FOUND"
    PRINT AT XY(4, 10), "FIRMWARE 1.1.0+ REQUIRED"
    PRINT AT XY(0, 12), "SEE GITHUB.COM/VISREALM/PICO9918"
    WHILE TRUE
    WEND
  END IF

  ' for the loading screen and the level selector
  VDP_REG(3) = (#MENU_ATTR - $800) / $40 ' the VDP adds the name table's $0C00 bits
  VDP_REG(29) = $02 ' 2K ECM pages
  VDP_REG(49) = $33 ' ECM3 Tiles and Sprites
  VDP_REG(50) = $02 ' Position-based attributes

  ' unpacking is slow, so only do it once
  IF tilesLoaded = 0 THEN
    tilesLoaded = 1
    GOSUB loadingShow
#if NABU
    GOSUB levelsOpen
#endif
    GOSUB loadTiles
    GOSUB helpLoad
  END IF

  terminalRate = TERMINAL_SLOW
  GOSUB levelSelect
  GOSUB palFadeOut

  VDP_REG(2) = defaultReg(2)
  VDP_REG(3) = defaultReg(3)

  ' leave the interrupts on, so that the music carries on from the menu
  VDP_ENABLE_INT_DISP_OFF

  VDP_REG(29) = $02 ' 2K ECM pages, 2x Horz Pages 
  VDP_REG(49) = $33 ' ECM3 Tiles and Sprites
  VDP_REG(50) = $02 ' Position-based attributes

  BANKSEL(1)

  DMA_INIT(#TILE_CACHE, $0000, 128, 48)
  GOSUB gpuWait

  VPOKE #VDP_SPRITE_ATTR, $d0 ' Initialize upper SAT terminator
  VPOKE #VDP_SPRITE_ATTR + $80, $d0 ' Initialize lower SAT terminator ($2780)

  ' tile mapping data
  DEFINE VRAM PLETTER #TILE_MAPPING_ADDR, 0, tileMapPletter
  DEFINE VRAM PLETTER #TILE_MAP_ADV_ADDR, 0, advancedTileMapPletter
  DEFINE VRAM PLETTER #GPU_STAGING_ADDR, 0, slurpPletter
  DMA_INIT(#GPU_STAGING_ADDR, #SLURP_ADDR, 100, 21) ' 21 frames

  ' Load the game GPU code up into high VRAM
  BANKSEL(MENU_BANK)
  gpuChunks = #gpuRetroplexBinChunkCount(0)
  #DESTADDR = #GPU_START_ADDR
  FOR I = 1 TO gpuChunks
    #SRCADDR = #gpuRetroplexBinChunkCatalogue(I - 1)
    DEFINE VRAM PLETTER #GPU_STAGING_ADDR, 0, VARPTR #SRCADDR
    DMA_INIT(#GPU_STAGING_ADDR, #DESTADDR, 128, 16) ' we don't need to wait for this, it's too fast
    #DESTADDR = #DESTADDR + $800
  NEXT I

  ' STAGE 1: Upload level data to staging area at $1800 (1-byte per tile)
  #LEVELADDR = #levelsdatCatalogue(LEVEL)
  BANKSEL(levelsdatBanks(LEVEL))
#if NABU
  IF LEVEL > BUILT_IN_LEVELS THEN #LEVELADDR = VARPTR bankData(0) ' see levelFetch
#endif
  DEFINE VRAM PLETTER #LEVEL_STAGING_ADDR, 0, VARPTR #LEVELADDR
  BANKSEL(1)

  DIM INFTEXT(3)
  PRINT AT $700, <3> VPEEK(#LEVEL_STAGING_ADDR + 3)
  DEFINE VRAM READ $1F00, 3, VARPTR INFTEXT(0)

  DIM LEVELTEXT(3)
  PRINT AT $700, <3> VPEEK(#LEVEL_STAGING_ADDR + 0)
  DEFINE VRAM READ $1F00, 3, VARPTR LEVELTEXT(0)

  DEFINE VRAM $1F00, 23, VARPTR rowBuffer(0)

  VDP_REG($36) = #GPU_START_ADDR / 256 ' set gpu start address msb
  VDP_REG($37) = #GPU_START_ADDR ' set gpu start address lsb (triggers)

  GOSUB gpuWait

  ' STAGE 3: Now $1800 is free, load bitmap layer
  DEFINE VRAM PLETTER #BITMAP_ADDR, 0, panelPletter
  VDP_REG(31) = $D4 ' Bitmap enable, Priority, opaque, fat, palette #4
  VDP_REG(32) = #BITMAP_ADDR / $40 ' addr >> 6
  VDP_REG(33) = 0 ' x
  VDP_REG(34) = 168 ' y
  VDP_REG(35) = 256 ' w (truncates to 0, but means 256)
  VDP_REG(36) = 24 ' h

  GOSUB gpuWait

  DEFINE VRAM PLETTER #BITMAP_FONT_ADDR, 0, bmpFontPletter

  GOSUB gpuWait

  VPOKE #BMP_X, 8
  VPOKE #BMP_Y, 14
  VPOKE #BMP_TEXT_ADDR, $1f00 / 256
  VPOKE #BMP_TEXT_ADDR + 1, $1f00 * 256 / 256
  VPOKE #BMP_TEXT_LEN, 23
  VPOKE #BMP_TEXT_COLOR, $90
  VDP_REG($37) = #GPU_RENDER_TEXT ' set gpu start address lsb (triggers) 

  GOSUB gpuWait ' it's still reading the title from there
  DEFINE VRAM $1f00, 3, VARPTR INFTEXT(0)

  VPOKE #BMP_X, 114
  VPOKE #BMP_TEXT_LEN, 3
  VPOKE #BMP_TEXT_COLOR, $40
  VDP_REG($37) = #GPU_RENDER_TEXT ' set gpu start address lsb (triggers) 

  GOSUB gpuWait
  VPOKE #BMP_X, 30
  VPOKE #BMP_Y, 3

  DEFINE VRAM $1f00, 3, VARPTR LEVELTEXT(0)

  VPOKE #BMP_TEXT_COLOR, $90
  VDP_REG($37) = #GPU_RENDER_TEXT ' set gpu start address lsb (triggers) 
  GOSUB gpuWait

  VPOKE $1f00, "0"
  VPOKE $1f01, "0"
  VPOKE $1f02, "0"

  VPOKE #BMP_X, 48
  VPOKE #BMP_TEXT_LEN, 2
  VPOKE #BMP_TEXT_COLOR, $40
  VDP_REG($37) = #GPU_RENDER_TEXT ' set gpu start address lsb (triggers) 
  GOSUB gpuWait
  VPOKE #BMP_X, 62
  VDP_REG($37) = #GPU_RENDER_TEXT ' set gpu start address lsb (triggers) 
  GOSUB gpuWait
  VPOKE #BMP_X, 76
  VDP_REG($37) = #GPU_RENDER_TEXT ' set gpu start address lsb (triggers) 

  ' NOTE: Hopefully, by this point, the level is loaded (though it might not be... )
  VPOKE #VDP_USER_INPUT, 0

  ' load the palette, but then fade it out using the gpu
  DEFINE VRAM PLETTER $2F80, 0, palettePletter ' copy source palette to VRAM
  GOSUB palFadeLoad

  VDP_ENABLE_INT

  GOSUB palFadeIn

  WAIT
  VDP_REG($36) = #GPU_UPDATE_SCROLL / 256 ' set gpu start address msb
  VDP_REG($37) = #GPU_UPDATE_SCROLL

  DIM FRAME_CNT
  DIM TICKS_CNT

  DIM SECONDS
  DIM MINUTES
  DIM HOURS

  VPOKE #BMP_Y, 3
  VPOKE #BMP_TEXT_LEN, 2
  VPOKE #BMP_TEXT_COLOR, $40

  MURPHY_PATT = $FF ' none yet
  paused = FALSE
  pauseGap = PAUSE_GAP_FRAMES

  WHILE TRUE
    WAIT

    ' Check if GPU halted (Murphy death or level exit countdown expired)
    GAME_RUNNING = (VDP_GPU_STATUS AND $80)

    IF GAME_RUNNING = 0 THEN EXIT WHILE    


    GOSUB updateNavInput
    GOSUB updatePause

    VPOKE #VDP_USER_INPUT, g_nav

    IF NOT paused THEN GOSUB updateLevel

  WEND
 
  ' level finished? remember the time and move the level selector on to the next one
  IF VPEEK(#VDP_LEVEL_COMPLETE) THEN GOSUB levelFinished

  GOSUB palFadeOut

  GOSUB soundPause
  VDP_DISABLE_INT_DISP_OFF

  GOSUB gpuWait
  IF saveChanged THEN GOSUB saveStore

  ' Reset VDP registers. Not $c0, which reloads the palette too. We left that all black
  VDP($32) = $80
  VDP_DISABLE_INT_DISP_OFF

  GOTO main

END

' for a message about the hardware
showFont: PROCEDURE
  DEFINE VRAM PLETTER #VDP_PATT_TAB1 + 32 * 8, 64 * 8, fontPattPletter
  VDP_ENABLE_INT
END

' pause the level, or carry on with it. the music stops too, and picks up where it was
togglePause: PROCEDURE
  paused = NOT paused
  IF paused THEN GOSUB soundPause ELSE GOSUB soundResume
END

' only in a level. call this after updateNavInput
updatePause: PROCEDURE
  g_nav = g_nav AND ($FF - NAV_HELP) ' quit is often help as well, and this is the same bit

  IF pauseKey THEN
    IF pauseGap = 0 THEN GOSUB togglePause
    pauseGap = PAUSE_GAP_FRAMES
    g_nav = NAV_NONE
  ELSE
    IF pauseGap THEN pauseGap = pauseGap - 1
  END IF

  IF paused THEN
    IF NAV(NAV_CANCEL) THEN GOSUB togglePause ELSE g_nav = NAV_PAUSED
  END IF
END

' the CPU's share of each frame of a level
updateLevel: PROCEDURE
  GOSUB sfxUpdate

  IF terminalRate <> TERMINAL_FAST THEN
    IF VPEEK(#VDP_TERMINAL_USED) THEN
      terminalRate = TERMINAL_FAST
      GOSUB terminalNext
    END IF
  END IF
  GOSUB animateTiles

  ' Update murphy
  PATT = VPEEK(#VDP_MURPHY_PATT)
  IF PATT <> MURPHY_PATT THEN
    MURPHY_PATT = PATT
    GOSUB showMurphy
  END IF
END

' the palette at $2F80 is copied by the gpu, scaled by $3EFF. starts off black
palFadeLoad: PROCEDURE
  VPOKE $3EFE, 0
  VPOKE $3EFF, 0
  DEFINE VRAM $3F00, VARPTR gpuPalFadeEnd(0) - VARPTR gpuPalFade(0), gpuPalFade
  VDP_REG($36) = $3F ' set gpu start address msb
  VDP_REG($37) = $00 ' set gpu start address lsb (triggers)
END

' fade the palette in over 32 frames
palFadeIn: PROCEDURE
  FOR C = 0 TO 16
    WAIT
    WAIT
    VPOKE $3EFF, C
    VDP_REG($37) = $00 ' set gpu start address lsb (triggers)
  NEXT C
END

' fade the palette out over 32 frames
palFadeOut: PROCEDURE
  VDP_REG($36) = $3F ' set gpu start address msb
  FOR C = 15 TO 0 STEP -1
    WAIT
    WAIT
    VPOKE $3EFF, C
    VDP_REG($37) = $00 ' set gpu start address lsb (triggers)
  NEXT C

  WAIT
END

' each frame, even while things are being unpacked
frameUpdate: PROCEDURE
  IF loadingX THEN GOSUB loadingFrame
  GOSUB sfxFrame
END

' the tiles which are always moving. call this every frame
animateTiles: PROCEDURE
  FRAME_CNT = FRAME_CNT + 1

  ' Update electrons
  IF (FRAME_CNT AND $07) = 0 THEN
    PATT = FRAME_CNT / 8
    PATT = PATT % 13
    IF PATT > 6 THEN PATT = 13 - PATT
    DEFINE VRAM #VDP_PATT_TAB1 + 188 * 8, 8 * 4, VARPTR electronPatt0(PATT * 32)
    DEFINE VRAM #VDP_PATT_TAB2 + 188 * 8, 8 * 4, VARPTR electronPatt1(PATT * 32)
    DEFINE VRAM #VDP_PATT_TAB3 + 188 * 8, 8 * 4, VARPTR electronPatt2(PATT * 32)
  END IF

  ' Update terminals
  IF ((FRAME_CNT + 4) AND terminalRate) = 0 THEN GOSUB terminalNext
END

' scroll the terminals' screens
terminalNext: PROCEDURE
  terminalFrame = terminalFrame + 32
  IF terminalFrame = 7 * 32 THEN terminalFrame = 0
  DEFINE VRAM #VDP_PATT_TAB1 + 116 * 8, 8 * 4, VARPTR terminalPatt0(terminalFrame)
  DEFINE VRAM #VDP_PATT_TAB2 + 116 * 8, 8 * 4, VARPTR terminalPatt1(terminalFrame)
  DEFINE VRAM #VDP_PATT_TAB3 + 116 * 8, 8 * 4, VARPTR terminalPatt2(terminalFrame)

  ' the used ones have red text. The same, but with colour 7 changed to 5. All except the
  ' bottom right, which has none. The menu has these patterns, so not until they're needed
  IF terminalRate = TERMINAL_FAST THEN
    DEFINE VRAM #VDP_PATT_TAB1 + 104 * 8, 8 * 3, VARPTR terminalPatt0(terminalFrame)
    DEFINE VRAM #VDP_PATT_TAB3 + 104 * 8, 8 * 3, VARPTR terminalPatt2(terminalFrame)
    FOR C = 0 TO 8 * 3 - 1
      I = terminalFrame + C
      VPOKE #VDP_PATT_TAB2 + 104 * 8 + C, terminalPatt1(I) AND NOT terminalPatt2(I)
    NEXT C
  END IF
END

' load PATT, one of Murphy's patterns
showMurphy: PROCEDURE
  DEFINE VRAM #VDP_PATT_TAB1 + 184 * 8, 8 * 4, VARPTR murphyPatt0(PATT * 32)
  DEFINE VRAM #VDP_PATT_TAB2 + 184 * 8, 8 * 4, VARPTR murphyPatt1(PATT * 32)
  DEFINE VRAM #VDP_PATT_TAB3 + 184 * 8, 8 * 4, VARPTR murphyPatt2(PATT * 32)
END

include "data/electron.bas"
include "data/terminal.bas"
include "data/murphy.bas"
include "save.bas"
include "menu.bas"
include "loading.bas"
include "help.bas"
include "levels.bas"
include "sound.bas"

include "gen/gpu/gpu-pal-fade.bin.bas"
include "gen/gpu/gpu-help-pan.bin.bas"

include "data/leveldata.bas"

#if BANK_SIZE
BANK 1
#endif
include "gen/pletter/palette.pletter.bas"
include "gen/pletter/tiles_1.pletter.bas"
include "gen/pletter/tiles_2.pletter.bas"
include "gen/pletter/sprites.pletter.bas"
include "gen/pletter/panel.pletter.bas"
include "gen/pletter/bmpfont.pletter.bas"
include "gen/pletter/tilemap.pletter.bas"
include "gen/pletter/slurp.pletter.bas"

#if BANK_SIZE
BANK MUSIC_BANK
#endif
include "data/music.bas"

#if BANK8
BANK MENU_BANK
#endif
include "gen/pletter/menu.pletter.bas"
include "gen/pletter/help.pletter.bas"

include "data/loading.bas"
include "gen/pletter/loading.pletter.bas"

' 32 characters each. 96 is a copyright sign
menuText:
  DATA BYTE "                                "
  DATA BYTE "    ", 96, " 2026 VISREALM  "
include "gen/version.bas" ' the rest of that line. see CMakeLists.txt
  DATA BYTE "SUPAPLEX ", 96, " 1991 STOPP+JESPERSEN "
#if COLECOVISION
  DATA BYTE " * OR HOLD BOTH FIRES FOR HELP  "
#elif SG1000
  DATA BYTE "'H' OR HOLD BOTH FIRES FOR HELP "
#else
  DATA BYTE "       PRESS 'H' FOR HELP       "
#endif
include "gen/gpu/gpu-menu-page.bin.bas"
#if TI994A
ASM even ; it starts with a table of words
#endif
include "gen/gpu/gpu-retroplex.bin.pletter.bas"
