# RetroPLEX

A Supaplex clone for TMS9918A powered computers with a [PICO9918](https://github.com/visrealm/pico9918) enhanced VDP replacement, written in [CVBasic](https://github.com/visrealm/CVBasic) with a TMS9900 assembly GPU engine.

## Build Status

| Platform | Windows | Linux | macOS |
|----------|---------|-------|-------|
| ROMs | [![](https://github.com/visrealm/retroplex/actions/workflows/build-windows.yml/badge.svg)](https://github.com/visrealm/retroplex/actions/workflows/build-windows.yml) | [![](https://github.com/visrealm/retroplex/actions/workflows/build-linux.yml/badge.svg)](https://github.com/visrealm/retroplex/actions/workflows/build-linux.yml) | [![](https://github.com/visrealm/retroplex/actions/workflows/build-macos.yml/badge.svg)](https://github.com/visrealm/retroplex/actions/workflows/build-macos.yml) |

## Supported devices

Any of the following, fitted with a **PICO9918** (or compatible enhanced VDP with sufficient VRAM) in place of the stock TMS9918A:

* TI-99/4A
* ColecoVision
* MSX
* NABU
* SC-3000/SG-1000

Can be compiled for other targets supported by CVBasic too.

### Video

[![RetroPLEX gameplay](https://img.visualrealmsoftware.com/youtube/thumb/A4wrG8Qgm84)](https://youtu.be/A4wrG8Qgm84)

### Play online

You can play the latest build for the TI-99/4A (with PICO9918) online courtesy of JS99'er: [RetroPLEX on JS99'er](https://js99er.visrealm.au/#/?cart=software/retroplex-8.bin)

## How to play

**Read the [instruction booklet](MANUAL.md)** (or the [glossy PDF](MANUAL.pdf)) for the full story, or start here:

Collect enough infotrons to open the exit, then leave through it. The help screen in the game describes everything you'll meet on the way.

| | Controls |
|---|---|
| Move | Joystick (or `E` `S` `D` `X` on the TI-99/4A) |
| Eat from next door | Fire and a direction |
| Plant a red disk | Hold fire without moving |
| Start a level | Fire |
| Pause | `P`. On the ColecoVision, `#` |
| Give up a level | `Q` (or `ESC` on the MSX and NABU). On the ColecoVision, `*` |
| Help (from the menu) | `H`. On the ColecoVision, `*` |

On the ColecoVision and SC-3000/SG-1000 you can also hold both fire buttons to give up a level or open the help.

There are 111 levels. The NABU has the first 30 in RAM, and gets the rest through its network adapter when you play them: from the matching `_nabu.dat` in the adapter's `Store` folder or, if it isn't there, from the release on GitHub. Your best time for each is saved in the PICO9918's flash.

## How it works

RetroPLEX loads the original Supaplex `LEVELS.DAT` and runs the game engine on the enhanced VDP's GPU. The host CPU (TMS9900, Z80, or 6502, depending on target) is used primarily for orchestration, audio, and I/O. Rendering, scrolling, and enemy logic run as TMS9900 assembly executing in VRAM on the GPU itself - that code is portable across hosts because it runs on the VDP.

## Hardware Requirements

- A supported host (see [Supported devices](#supported-devices)) fitted with a **PICO9918** in place of the stock TMS9918A, with firmware 1.1.0 or later
- TI-99/4A additionally needs a 32K memory expansion
- A way to run the built cartridge/ROM on the host (cartridge loader, disk, emulator with PICO9918 support, etc.)

## Status

Playable, with sound, music and saved best times. Still being tested and polished, so expect some rough edges.

## Building

You'll need CMake 3.13 or later, Python 3 with Pillow, Git and a C compiler. Everything else is downloaded and built for you.

```bash
git clone https://github.com/visrealm/retroplex.git
cd retroplex
mkdir build
cd build
cmake ..
cmake --build . --target all_platforms
```

The ROMs end up in `build/roms/`. See [BUILDING.md](BUILDING.md) for building a single platform, how the build works and where everything is.

## Credits

- Original Supaplex - Dream Factory / Digital Integration (1991)

## License

This code is licensed under the [MIT](https://opensource.org/licenses/MIT "MIT") license.

Supaplex and its assets remain the property of their respective owners. This repository contains no original Supaplex code or artwork; `LEVELS.DAT` is the standard community level pack bundled for compatibility testing.
