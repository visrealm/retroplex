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

CONST #HELP_KEY_POS             = XY(0, 20) ' which key gives up depends on the keyboard

' both pages are kept up here, names then attributes just like on the screen, for the GPU to copy from
CONST #HELP_PAGES               = $C000
CONST #HELP_PAGE_SIZE           = $0800
CONST #HELP_ATTR                = #MENU_ATTR - $1800

CONST #HELP_SNIK_FRAMES         = #HELP_PAGE_SIZE + XY(0, 17) ' in the second page

DIM helpStep ' 8 frames each
DIM #helpFrom, #helpTo ' offsets into the pages, and the screen

' copy a rectangle to the screen from the pages
DEF FN HELP_COPY(#F, #T, W, H) = #helpFrom = #F : #helpTo = #T : DMA_WIDTH = W : DMA_HEIGHT = H : GOSUB helpCopy

helpScreen: PROCEDURE
  GOSUB menuClose

  ' the font goes over some of the tiles. We don't use those ones
  BANKSEL(1)
  GOSUB loadTiles
  DEFINE VRAM PLETTER #VDP_PATT_TAB1 + 32 * 8, 0, fontPattPletter
  DEFINE VRAM PLETTER #VDP_PATT_TAB2 + 32 * 8, 0, fontPattPletter
  DEFINE VRAM PLETTER #VDP_PATT_TAB3 + 32 * 8, 0, fontPattPletter
  DEFINE VRAM PLETTER $2F80, 0, palettePletter

  BANKSEL(MENU_BANK)
  DEFINE VRAM PLETTER $1800, 0, helpNames1Pletter
  DEFINE VRAM PLETTER #MENU_ATTR, 0, helpAttrs1Pletter
  DMA_INIT($1800, #HELP_PAGES + #HELP_PAGE_SIZE, 128, 14)
  GOSUB gpuWait
  DEFINE VRAM PLETTER $1800, 0, helpNames0Pletter
  DEFINE VRAM PLETTER #MENU_ATTR, 0, helpAttrs0Pletter
  DMA_INIT($1800, #HELP_PAGES, 128, 14)
  GOSUB gpuWait
  BANKSEL(1)

#if TI994A
  PRINT AT #HELP_KEY_POS, "/"
#elif COLECOVISION
  PRINT AT #HELP_KEY_POS, "*"
#elif MSX
  PRINT AT #HELP_KEY_POS, "BACKSPACE"
#else
  PRINT AT #HELP_KEY_POS, "DEL"
#endif

  VPOKE #VDP_SPRITE_ATTR, $D0
  GOSUB palFadeLoad
  GOSUB menuOpen

  helpStep = 0
  FRAME_CNT = 0
  DO
    WAIT
    GOSUB animateTiles
    IF (FRAME_CNT AND 7) = 2 THEN GOSUB helpAnimate ' not when the electrons are
    GOSUB updateNavInput
  LOOP UNTIL g_nav

  GOSUB menuClose
  GOSUB menuInit
  GOSUB renderLevelPage
  GOSUB menuOpen

  ' so that the button we came back with doesn't start a level
  WHILE g_nav
    WAIT
    GOSUB updateNavInput
  WEND
END

helpAnimate: PROCEDURE
  helpStep = helpStep + 1

  ' take turns between what they do and what they're called
  IF (helpStep AND 31) = 0 THEN
    #helpFrom = XY(4, 3)
    IF helpStep AND 32 THEN #helpFrom = #helpFrom + #HELP_PAGE_SIZE
    HELP_COPY(#helpFrom, XY(4, 3), 28, 14)
  END IF

  HELP_COPY(#HELP_SNIK_FRAMES + (helpStep AND 7) * 3, XY(1, 15), 2, 2)
END

helpCopy: PROCEDURE
  DMA_STRIDE = 32
  #DMA_SRC = #helpFrom + #HELP_PAGES
  #DMA_DST = #helpTo + $1800
  GOSUB dmaCopy
  #DMA_SRC = #DMA_SRC + #HELP_ATTR
  #DMA_DST = #DMA_DST + #HELP_ATTR
  GOSUB dmaCopy
END

menuClose: PROCEDURE
  GOSUB palFadeOut
  GOSUB soundPause
  VDP_DISABLE_INT_DISP_OFF
  GOSUB gpuWait
END

' carry on with the music from where it was
menuOpen: PROCEDURE
  VDP_ENABLE_INT
  PLAY FULL
  GOSUB palFadeIn
END
