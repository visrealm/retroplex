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
  CONST BUILT_IN_LEVELS           = 30 ' the rest are in a file. must match cvpletter.py
#else
  CONST BANK_SIZE                 = 0
#endif

CONST ALL_LEVELS                  = 111
#if NABU
  DEF FN LEVEL_COUNT = levelCount
#else
  CONST LEVEL_COUNT               = ALL_LEVELS
#endif

CONST MENU_ROWS                   = 15
#if NABU
  DEF FN MENU_LAST_FIRST = (levelCount - MENU_ROWS)
#else
  CONST MENU_LAST_FIRST           = LEVEL_COUNT - MENU_ROWS ' the lowest it scrolls
#endif

#if BANK_SIZE
BANK ROM 128
#endif
