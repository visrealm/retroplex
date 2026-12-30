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

CONST NAV_NONE                  = 0
CONST NAV_DOWN                  = 1
CONST NAV_UP                    = 2
CONST NAV_LEFT                  = 4
CONST NAV_RIGHT                 = 8
CONST NAV_OK                    = 16
CONST NAV_CANCEL                = 32
CONST NAV_HELP                  = 64

' Directions and fire are the same everywhere. Quit and help are <Q> and <H>, or both <*>
' on a Coleco pad. CVBasic only gives us letters on the TI, so on the others we either look
' at the keyboard matrix ourselves (a row to select, and the key's bit in it, 0 = pressed)...
#if MSX
  CONST KEY_ROW_PORT              = $AA
  CONST KEY_DATA_PORT             = $A9
  CONST KEY_Q_ROW                 = 4
  CONST KEY_Q_BIT                 = $40
  CONST KEY_H_ROW                 = 3
  CONST KEY_H_BIT                 = $20
#elif SG1000
  CONST KEY_ROW_PORT              = $DE
  CONST KEY_DATA_PORT             = $DC
  CONST KEY_Q_ROW                 = 0
  CONST KEY_Q_BIT                 = $02
  CONST KEY_H_ROW                 = 5
  CONST KEY_H_BIT                 = $04
#endif

#if NABU
  ' ...or on the NABU, get in before the keyboard interrupt, which drops them. We're in RAM,
  ' so we can change its vector. For anything else, carry on after its own IN
inputInit: PROCEDURE
  ASM  ld hl,nabu_letters
  ASM  ld (nabu_int+4),hl
END

  ASM nabu_letters:
  ASM  push af
  ASM  push bc
  ASM  push hl
  ASM  in a,($90)
  ASM  ld c,a
  ASM  and $df
  ASM  cp $51
  ASM  jr z,nabu_letter
  ASM  cp $48
  ASM  jr z,nabu_letter
  ASM  ld a,c
  ASM  jp keyboard_handler+5
  ASM nabu_letter:
  ASM  ld (nabu_data2),a
  ASM  pop hl
  ASM  pop bc
  ASM  pop af
  ASM  ei
  ASM  reti
#else
inputInit: PROCEDURE
END
#endif

DEF FN NAV(v) =(g_nav AND(v))

' -----------------------------------------------------------------------------
' centralised navigation handling for kb and joystick
' -----------------------------------------------------------------------------
updateNavInput: PROCEDURE
  g_nav = NAV_NONE

  ' <DOWN> or <X>
  IF CONT.DOWN OR(CONT1.KEY = "X") THEN g_nav = g_nav OR NAV_DOWN

  ' <UP> or <E>
  IF CONT.UP OR(CONT1.KEY = "E") THEN g_nav = g_nav OR NAV_UP

  ' <RIGHT> or <D> or (<.> [>])
  IF CONT.RIGHT OR(CONT1.KEY = "D") OR(CONT1.KEY = ".") THEN g_nav = g_nav OR NAV_RIGHT

  ' <LEFT> or <S> or (<,> [<])
  IF CONT.LEFT OR(CONT1.KEY = "S") OR(CONT1.KEY = ",") THEN g_nav = g_nav OR NAV_LEFT

  ' <LBUTTON> or <SPACE> OR <ENTER>
  IF CONT.BUTTON OR CONT.BUTTON2 OR(CONT1.KEY = " ") OR(CONT1.KEY = 11) THEN g_nav = g_nav OR NAV_OK

  ' quit and help
#if COLECOVISION
  IF CONT1.KEY = 10 THEN g_nav = g_nav OR NAV_CANCEL OR NAV_HELP
#elif KEY_ROW_PORT
  keyRow = KEY_Q_ROW
  GOSUB readKeyRow
  IF (keyBits AND KEY_Q_BIT) = 0 THEN g_nav = g_nav OR NAV_CANCEL
  keyRow = KEY_H_ROW
  GOSUB readKeyRow
  IF (keyBits AND KEY_H_BIT) = 0 THEN g_nav = g_nav OR NAV_HELP
#else
  IF CONT1.KEY = "Q" THEN g_nav = g_nav OR NAV_CANCEL
  IF CONT1.KEY = "H" THEN g_nav = g_nav OR NAV_HELP
#endif
END

#if KEY_ROW_PORT
' The interrupt reads the keyboard too, so keep it out. An SG-1000 without a keyboard has the
' joystick on all of these ports, so make sure that the row was really selected
readKeyRow: PROCEDURE
  ASM DI
  OUT KEY_ROW_PORT, (INP(KEY_ROW_PORT) AND $F0) OR keyRow
  keyBits = INP(KEY_DATA_PORT)
  IF (INP(KEY_ROW_PORT) AND $0F) <> keyRow THEN keyBits = $FF
  ASM EI
END
#endif

' so that whatever was pressed on the last screen does nothing on this one
waitForRelease: PROCEDURE
  WHILE g_nav
    WAIT
    GOSUB updateNavInput
  WEND
END

' -----------------------------------------------------------------------------
' delay between user input (2/15th second)
' -----------------------------------------------------------------------------
delay: PROCEDURE
  VDP_ENABLE_INT
  FOR del = 1 TO 6
    WAIT
    GOSUB updateNavInput
    IF g_nav = 0 THEN EXIT FOR
  NEXT del
END
