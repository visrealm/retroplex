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

' Music uses all of the channels. Effects borrow the third tone channel (harmony) and
' the noise (drums) while they play.

' effect ids, in order of priority. must match SFX_xxx in constants.a99
CONST SFX_DEATH                 = 7 ' this and the exit stop the music
CONST SFX_RETRIGGER             = 8 ' steps before an effect can interrupt itself

#if NABU
  CONST SOUND_AY                = 1
  CONST SOUND_MIX               = $40 ' upper bits are i/o port directions
#elif MSX
  CONST SOUND_AY                = 1
  CONST SOUND_MIX               = $80
#else
  CONST SOUND_AY                = 0
#endif

DIM sfxId    ' playing now. 0 = none
DIM sfxPos   ' next step
DIM sfxTick
DIM sfxSteps ' played so far
DIM sfxVol
DIM sfxTone
DIM musicOver ' stopped until we're back at the level selector

' -----------------------------------------------------------------------------
' start the music, for the level selector. It carries on into the level
' -----------------------------------------------------------------------------
soundSelector: PROCEDURE
    musicOver = FALSE
    GOSUB musicPlay
    PLAY FULL
  END

' -----------------------------------------------------------------------------
' silence, for while interrupts are off. the music would be stuck on a note
' -----------------------------------------------------------------------------
soundPause: PROCEDURE
    PLAY NONE
    sfxId = 0
#if SOUND_AY
    SOUND 5,,0
    SOUND 6,,0
    SOUND 7,,0
    SOUND 9,,SOUND_MIX + $38
#else
    SOUND 0,,0
    SOUND 1,,0
    SOUND 2,,0
    SOUND 3,,0
#endif
  END

' -----------------------------------------------------------------------------
' carry on with the music from where it was
' -----------------------------------------------------------------------------
soundResume: PROCEDURE
    IF NOT musicOver THEN PLAY FULL
  END

' -----------------------------------------------------------------------------
' start the effect the gpu is asking for, unless a more important one is playing
' -----------------------------------------------------------------------------
sfxUpdate: PROCEDURE
    CH = VPEEK(#VDP_SFX)
    IF CH THEN
      VPOKE #VDP_SFX, 0
      IF CH > sfxId OR (CH = sfxId AND sfxSteps >= SFX_RETRIGGER) THEN
        sfxId = 0 ' keep sfxFrame away while we change it
        IF CH >= SFX_DEATH THEN
          musicOver = TRUE
          GOSUB soundPause
        END IF
        IF NOT musicOver THEN PLAY SIMPLE NO DRUMS ' we need the noise channel
        sfxPos = #sfxStart(CH - 1) - VARPTR sfxVolumes(0)
        sfxTick = 0
        sfxSteps = 0
        sfxId = CH
      END IF
    END IF
  END

' -----------------------------------------------------------------------------
' play the current effect. called every frame, from the interrupt
' -----------------------------------------------------------------------------
sfxFrame: PROCEDURE
    IF sfxId THEN
      sfxTick = sfxTick + 1
      IF sfxTick AND 1 THEN
        sfxVol = sfxVolumes(sfxPos)
        sfxTone = sfxTones(sfxPos)
#if SOUND_AY
        ' one volume for both, so use the louder
        IF sfxVol >= $10 THEN
          SOUND 9, 12, SOUND_MIX + $18
          IF (sfxVol / 16) > (sfxVol AND 15) THEN sfxVol = sfxVol / 16
        ELSE
          SOUND 9,, SOUND_MIX + $38
        END IF
        SOUND 7, sfxTone * 4, sfxVol AND 15
#else
        SOUND 2, sfxTone * 4, sfxVol AND 15
        SOUND 3, sfxNoise(sfxId - 1), sfxVol / 16
#endif
        sfxPos = sfxPos + 1
        IF sfxSteps < SFX_RETRIGGER THEN sfxSteps = sfxSteps + 1
        IF sfxTone = 0 THEN ' end
          IF NOT musicOver THEN PLAY FULL
          sfxId = 0
        END IF
      END IF
    END IF
  END

' first step of each effect. these are words, so keep them straight after the code, where the
' address is even (for the TI-99/4A)
#sfxStart:
  DATA VARPTR sfxBase(0)
  DATA VARPTR sfxPush(0)
  DATA VARPTR sfxFall(0)
  DATA VARPTR sfxBug(0)
  DATA VARPTR sfxInfotron(0)
  DATA VARPTR sfxExplosion(0)
  DATA VARPTR sfxExplosion(0) ' Murphy's
  DATA VARPTR sfxExit(0)

' the type of noise each effect uses
#if NOT SOUND_AY
sfxNoise:
  DATA BYTE 5, 5, 6, 5, 4, 6, 6, 4
#endif

' steps are two frames each. shaped after the original samples. sfxTones has the same steps
' noise volume << 4 | tone volume
sfxVolumes:
sfxBase:
  DATA BYTE $8A, $00
sfxPush:
  DATA BYTE $D9, $D9, $EA, $EA, $EA, $A6, $51, $00
sfxFall:
  DATA BYTE $EC, $DB, $DB, $DB, $EC, $CA, $75, $31, $00
sfxBug:
  DATA BYTE $DC, $DC, $DC, $CB, $BA, $98, $65, $00
sfxInfotron:
  DATA BYTE $0E, $0D, $0D, $0C, $0C, $0B, $0A, $0A, $09, $08, $07, $06, $03, $02, $00
sfxExplosion:
  DATA BYTE $FC, $FC, $FC, $FC, $FC, $FC, $FC, $FC, $EB, $EB, $EB, $EB, $EB, $DA, $DA, $C9
  DATA BYTE $C9, $B8, $B8, $A7, $96, $85, $74, $63, $41, $20, $00
sfxExit:
  DATA BYTE $0F, $0F, $0E, $0C, $0B, $0A, $0A, $0B, $0D, $0D, $0C, $0D, $0E, $0D, $0C, $0B
  DATA BYTE $0B, $09, $0D, $0D, $0D, $0D, $0D, $0D, $0C, $0B, $0B, $0A, $0C, $0C, $0C, $0B
  DATA BYTE $0A, $0A, $0A, $09, $08, $06, $04, $03, $03, $02, $02, $07, $0C, $0E, $0E, $0D
  DATA BYTE $0C, $0B, $0A, $09, $07, $05, $03, $00

' tone period / 4. 0 = end
sfxTones:
  DATA BYTE 62, 0 ' base
  DATA BYTE 157, 157, 147, 88, 79, 88, 79, 0 ' push
  DATA BYTE 94, 133, 125, 140, 157, 186, 186, 233, 0 ' fall
  DATA BYTE 125, 35, 118, 47, 83, 47, 118, 0 ' bug
  DATA BYTE 56, 49, 47, 56, 49, 47, 56, 47, 56, 56, 47, 56, 47, 56, 0 ' infotron
  DATA BYTE 83, 105, 149, 74, 94, 125, 79, 105, 125, 99, 166, 140, 83, 149, 186, 105 ' explosion
  DATA BYTE 166, 200, 149, 215, 186, 125, 200, 215, 233, 233, 0
  DATA BYTE 37, 37, 35, 35, 70, 70, 70, 35, 47, 23, 47, 23, 42, 21, 42, 42 ' exit
  DATA BYTE 42, 83, 47, 23, 47, 23, 56, 28, 56, 28, 56, 56, 70, 35, 70, 35
  DATA BYTE 70, 70, 70, 70, 70, 70, 70, 70, 70, 70, 70, 35, 56, 70, 28, 17
  DATA BYTE 35, 56, 56, 70, 70, 70, 70, 0

musicPlay: PROCEDURE
    BANKSEL(MUSIC_BANK)
    PLAY tune
    BANKSEL(1)
  END
