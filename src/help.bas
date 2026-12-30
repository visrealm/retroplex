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
  DEFINE VRAM PLETTER $1800, 0, helpNamesPletter
  DEFINE VRAM PLETTER #MENU_ATTR, 0, helpAttrsPletter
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

  GOSUB waitForInput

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
