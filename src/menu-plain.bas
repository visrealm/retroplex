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

' The level selector's screen, for when there isn't room for menu.bas

menuInit: PROCEDURE
END

menuShow: PROCEDURE
END

menuUpdate: PROCEDURE
  PRINT AT XY(0, SCR_IDX - 1), " "
  PRINT AT XY(0, SCR_IDX + 1), " "
  PRINT AT XY(31, SCR_IDX - 1), " "
  PRINT AT XY(31, SCR_IDX + 1), " "
  PRINT AT XY(0, SCR_IDX), ">"
  PRINT AT XY(31, SCR_IDX), "<"
END

renderLevelPage: PROCEDURE
  FILL_BUFFER(" ")
  FOR Y = 0 TO 23
    DEFINE VRAM $1800 + XY(0, Y), 32, VARPTR rowBuffer(0)
  NEXT Y

  FOR I = 0 TO MENU_ROWS - 1
    LEVEL = PAGE * MENU_ROWS + I + 1
    IF LEVEL <= LEVEL_COUNT THEN
      GOSUB levelTitleAddr
      DEFINE VRAM READ #TITLEADDR, 23, VARPTR rowBuffer(0)
      PRINT AT XY(2, I), <3>LEVEL
      DEFINE VRAM $1800 + XY(7, I), 23, VARPTR rowBuffer(0)
    END IF
  NEXT I
END

levelFinished: PROCEDURE
  GOSUB selectNextLevel
END
