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

' The loading screen. A snik snak chases Murphy through some base while everything is unpacked.
' It's only there the first time, and it has $1800 to $1EFF to itself until then. It's made by
' loading_to_bas.py

CONST #LOADING_SPRITES          = $3E00
CONST LOADING_START             = 24 ' where Murphy is
CONST LOADING_END               = 232
CONST LOADING_GAP               = 24 ' how far back the snik snak is
CONST LOADING_TUNNEL            = 11 ' first row
CONST #LOADING_UNPACKED         = $2000 ' three planes, $300 apart

' our patterns. The level selector's tiles and font go around them
CONST LOADING_PATT              = 160 ' the base
CONST LOADING_BLANK             = LOADING_PATT + 4
CONST LOADING_SNIK              = LOADING_PATT + 8
CONST LOADING_PATT_BYTES        = 20 * 8
CONST LOADING_MURPHY            = LOADING_PATT + 20
CONST LOADING_ATTR              = $50 + ATTR_SELECTED ' facing right, opaque
CONST LOADING_MURPHY_FIRST      = 2 ' in murphy.bas. facing left

loadingShow: PROCEDURE
  BANKSEL(MENU_BANK)
  DEFINE VRAM #VDP_PATT_TAB1 + LOADING_PATT * 8, LOADING_PATT_BYTES, loadingPatt0
  DEFINE VRAM #VDP_PATT_TAB2 + LOADING_PATT * 8, LOADING_PATT_BYTES, loadingPatt1
  DEFINE VRAM #VDP_PATT_TAB3 + LOADING_PATT * 8, LOADING_PATT_BYTES, loadingPatt2
  DEFINE VRAM PLETTER $1800, 0, loadingScreenPletter
  DEFINE VRAM PLETTER $2F80, 0, menuPalettePletter
  VPOKE $2F80 + ATTR_SELECTED * 8, 0 ' what's behind them is black, not the highlight
  VPOKE $2F81 + ATTR_SELECTED * 8, 0
  BANKSEL(1)

  DEFINE VRAM #VDP_PATT_TAB1 + LOADING_MURPHY * 8, 4 * 32, VARPTR murphyPatt0(LOADING_MURPHY_FIRST * 32)
  DEFINE VRAM #VDP_PATT_TAB2 + LOADING_MURPHY * 8, 4 * 32, VARPTR murphyPatt1(LOADING_MURPHY_FIRST * 32)
  DEFINE VRAM #VDP_PATT_TAB3 + LOADING_MURPHY * 8, 4 * 32, VARPTR murphyPatt2(LOADING_MURPHY_FIRST * 32)

  DEFINE VRAM #LOADING_SPRITES, 9, loadingSprites
  VDP_REG(5) = #LOADING_SPRITES / $80

  GOSUB palFadeLoad
  VPOKE $3EFF, 16 ' no time to fade
  VDP_REG($37) = $00
  GOSUB gpuWait

  loadingX = LOADING_START
  VDP_ENABLE_INT
END

' put R rows of eight patterns from each plane at pattern P of #D
DEF FN COPY_TILES(#D, P, R) = #DESTADDR = #D + (P) * 8 : C = R : GOSUB copyTiles

copyTiles: PROCEDURE
  #SRCADDR = #LOADING_UNPACKED
  FOR I = 0 TO 2
    DMA_INIT(#SRCADDR, #DESTADDR, 64, C)
    GOSUB gpuWait
    #SRCADDR = #SRCADDR + $300
    #DESTADDR = #DESTADDR + $800
  NEXT I
END

' patterns for everything in a level. keeps them in the cache
loadTiles: PROCEDURE
  BANKSEL(1)
  DEFINE VRAM PLETTER #LOADING_UNPACKED, 0, spritesPatt0Pletter
  DEFINE VRAM PLETTER #LOADING_UNPACKED + $300, 0, spritesPatt1Pletter
  DEFINE VRAM PLETTER #LOADING_UNPACKED + $600, 0, spritesPatt2Pletter
  COPY_TILES(#TILE_CACHE, 184, 9)

  DEFINE VRAM PLETTER #LOADING_UNPACKED, 0, tiles1Patt0Pletter
  DEFINE VRAM PLETTER #LOADING_UNPACKED + $300, 0, tiles1Patt1Pletter
  DEFINE VRAM PLETTER #LOADING_UNPACKED + $600, 0, tiles1Patt2Pletter
  COPY_TILES(#TILE_CACHE, 0, 8)

  DEFINE VRAM PLETTER #LOADING_UNPACKED, 0, tiles2Patt0Pletter
  DEFINE VRAM PLETTER #LOADING_UNPACKED + $300, 0, tiles2Patt1Pletter
  DEFINE VRAM PLETTER #LOADING_UNPACKED + $600, 0, tiles2Patt2Pletter
  COPY_TILES(#TILE_CACHE, 96, 11)

  GOSUB menuPatterns
END

loadingHide: PROCEDURE
  loadingX = 0
  VDP_DISABLE_INT_DISP_OFF
  VDP_REG(5) = defaultReg(5)
END

' from the interrupt, so it can't use anything which the rest of the code does
loadingFrame: PROCEDURE
  IF loadingX < LOADING_END THEN loadingX = loadingX + 1

  ' eat the base in front of him
  IF (loadingX AND 7) = 0 THEN
    #loadingCell = loadingX / 8
    #loadingCell = #loadingCell + $1800 + XY(1, LOADING_TUNNEL)
    VPOKE #loadingCell, LOADING_BLANK
    VPOKE #loadingCell + 32, LOADING_BLANK
    VPOKE #loadingCell + #MENU_ATTR - $1800, 0
    VPOKE #loadingCell + #MENU_ATTR - $1800 + 32, 0
  END IF

  VPOKE #LOADING_SPRITES + 1, loadingX
  VPOKE #LOADING_SPRITES + 2, loadingMurphy(loadingX / 4 AND 3)
  VPOKE #LOADING_SPRITES + 5, loadingX - LOADING_GAP
  VPOKE #LOADING_SPRITES + 6, loadingSnik(loadingX / 2 AND 7)
END

loadingSprites:
  DATA BYTE LOADING_TUNNEL * 8 - 1, LOADING_START, LOADING_MURPHY, LOADING_ATTR
  DATA BYTE LOADING_TUNNEL * 8 - 1, LOADING_START - LOADING_GAP, LOADING_SNIK, LOADING_ATTR
  DATA BYTE $D0

' patterns, in the same order as they are in a level
loadingMurphy:
  DATA BYTE LOADING_MURPHY, LOADING_MURPHY + 8, LOADING_MURPHY + 12, LOADING_MURPHY + 4
loadingSnik:
  DATA BYTE LOADING_SNIK, LOADING_SNIK + 4, LOADING_SNIK + 4, LOADING_SNIK + 8
  DATA BYTE LOADING_SNIK + 8, LOADING_SNIK + 4, LOADING_SNIK + 4, LOADING_SNIK
