#!/usr/bin/env python3
#
# Project: retroplex
#
# Copyright (c) 2026 Troy Schrapel
#
# This code is licensed under the MIT license
#
# https://github.com/visrealm/retroplex
#
"""Convert the Supaplex MIDI (4 single-note voices) to CVBasic MUSIC statements.

  python tools/midi_to_music.py res/music.mid src/data/music.bas

CVBasic has three tone channels and a drum track:

  1: melody    2: bass    3: harmony (only heard with PLAY FULL)
"""

import argparse
import struct

TICKS_PER_ROW = 30  # a 16th note
FRAMES_PER_ROW = 6  # the player runs at 50Hz and the tune at 125bpm, so this is exact

# MIDI program: (track, priority, CVBasic instrument, transpose, longest note in rows).
# The programs are the samples in the tune's S3M version. Transposing puts them where
# the samples sound, moved into the range of the SN76489, which stops at A2.
MELODY, BASS = 0, 1
INSTRUMENTS = {
    0: (BASS, 1, 'Z', 12, 8),     # synth bass (instrument Z sounds an octave down)
    1: (BASS, 0, 'Y', 12, 12),    # synth
    2: (MELODY, 4, 'X', 0, 12),   # brass (instrument X sounds an octave up)
    7: (MELODY, 3, 'Y', 12, 12),  # echo
    9: (MELODY, 2, 'W', 12, 6),   # chimes
    3: (MELODY, 1, 'Y', 12, 16),  # strings
}
# In order of preference when they fall together
DRUMS = {6: 'M3', 5: 'M1', 8: 'M1', 4: 'M2'}  # snare, kick, kick 2, hi-hat

NOTES = ('C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B')


def note_name(note, instrument):
    if not 36 <= note <= 96:
        raise ValueError(f'note {note} is out of range')
    name = NOTES[note % 12]
    return f'{name[0]}{note // 12 - 1}{name[1:]}{instrument}'


def read_notes(data):
    """Returns {row: [(program, note)]} and the length in rows"""
    if data[:4] != b'MThd':
        raise ValueError('not a MIDI file')
    tracks, division = struct.unpack('>HH', data[10:14])
    if division != TICKS_PER_ROW * 4:
        raise ValueError(f'unexpected time division {division}')

    rows, end, pos = {}, 0, 14
    for _ in range(tracks):
        size = struct.unpack('>I', data[pos + 4:pos + 8])[0]
        pos += 8
        track_end = pos + size
        tick = status = 0
        program = {}

        def varlen(p):
            value = 0
            while True:
                value = value << 7 | data[p] & 0x7F
                p += 1
                if data[p - 1] < 0x80:
                    return value, p

        while pos < track_end:
            delta, pos = varlen(pos)
            tick += delta
            if data[pos] >= 0xF0:  # meta or sysex
                pos += 2 if data[pos] == 0xFF else 1
                size, pos = varlen(pos)
                pos += size
                continue
            if data[pos] & 0x80:
                status = data[pos]
                pos += 1
            kind, channel = status >> 4, status & 15
            if kind == 0xC:
                program[channel] = data[pos]
            elif kind == 0x9 and data[pos + 1]:
                row = round(tick / TICKS_PER_ROW)
                rows.setdefault(row, []).append((program[channel], data[pos]))
                end = max(end, row + 1)
            pos += 1 if kind in (0xC, 0xD) else 2
    return rows, (end + 63) // 64 * 64


def convert(rows, length):
    """Returns a list of (melody, bass, harmony, drum), and how many notes didn't fit"""
    playing = [None] * 3  # (priority, last row) for each channel
    output, dropped = [], 0
    for row in range(length):
        line = ['S'] * 3
        for channel in range(3):
            if playing[channel] and row > playing[channel][1]:
                playing[channel] = None
                line[channel] = '-'
            elif not playing[channel]:
                line[channel] = '-'

        events = rows.get(row, [])
        taken = set()
        for program, note in sorted((e for e in events if e[0] in INSTRUMENTS),
                                    key=lambda e: -INSTRUMENTS[e[0]][1]):
            home, priority, instrument, transpose, longest = INSTRUMENTS[program]
            for channel in (home, 2):
                holding = playing[channel]
                if channel in taken or (holding and holding[0] > priority):
                    continue
                playing[channel] = (priority, row + longest - 1)
                line[channel] = note_name(note + transpose, instrument)
                taken.add(channel)
                break
            else:
                dropped += 1

        programs = {e[0] for e in events}
        drum = next((name for program, name in DRUMS.items() if program in programs), '-')
        output.append((*line, drum))
    return output, dropped


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('input')
    parser.add_argument('output')
    args = parser.parse_args()

    with open(args.input, 'rb') as f:
        rows, length = read_notes(f.read())
    lines, dropped = convert(rows, length)

    with open(args.output, 'w', newline='\r\n') as f:
        f.write("' Generated by tools/midi_to_music.py from res/music.mid. Do not edit\n\n")
        f.write(f'tune:\n  DATA BYTE {FRAMES_PER_ROW}\n')
        for i, line in enumerate(lines):
            if i % 64 == 0:
                f.write(f"  ' {i // 64}\n")
            f.write(f'  MUSIC {",".join(line)}\n')
        f.write('  MUSIC REPEAT\n')

    print(f'{length} rows, {length * 4 + 5} bytes, {length * FRAMES_PER_ROW / 50:.0f}s, '
          f'{dropped} of {sum(map(len, rows.values()))} notes dropped')


if __name__ == '__main__':
    main()
