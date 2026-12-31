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

#if TI994A
  CONST BANK_SIZE                 = 8
  CONST BANK8                     = 1
  CONST MUSIC_BANK                = 8
  CONST MENU_BANK                 = 9
#elif COLECOVISION
  CONST TWO_BUTTONS               = 1 ' always. see input.bas
  CONST BANK_SIZE                 = 16
  CONST MUSIC_BANK                = 5
  CONST MENU_BANK                 = 5
#elif MSX
  CONST BANK_SIZE                 = 16
  CONST MUSIC_BANK                = 5
  CONST MENU_BANK                 = 5
#elif SG1000
  CONST TWO_BUTTONS               = 1
  CONST BANK_SIZE                 = 16
  CONST MUSIC_BANK                = 5
  CONST MENU_BANK                 = 5
#elif NABU
  CONST BANK_SIZE                 = 0
  CONST MUSIC_BANK                = 0
  CONST MENU_BANK                 = 0
  CONST LEVEL_COUNT               = 45 ' what fits below the stack at $E000. see leveldata.bas
#else
  CONST BANK_SIZE                 = 0
#endif

#if NOT LEVEL_COUNT
  CONST LEVEL_COUNT               = 111
#endif

CONST MENU_ROWS                   = 15
CONST MENU_LAST_FIRST             = LEVEL_COUNT - MENU_ROWS ' the lowest it scrolls

#if BANK_SIZE
BANK ROM 128
#endif
