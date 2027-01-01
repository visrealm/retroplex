# Building RetroPLEX

## Prerequisites

* CMake 3.13 or later
* Python 3 with Pillow (for graphics conversion - see `tools/requirements.txt`)
* Git
* C compiler (GCC, Clang, MSVC, etc.)

The build system automatically downloads and builds all required tools from source:

* [CVBasic](https://github.com/visrealm/CVBasic) - Cross-compiler
* [gasm80](https://github.com/visrealm/gasm80) - Z80/6502 assembler
* [XDT99](https://github.com/endlos99/xdt99) - TI-99/4A cross-assembler
* [Pletter](https://github.com/nanochess/Pletter) - Graphics compression

## Quick Start

```bash
# Clone the repository
git clone https://github.com/visrealm/retroplex.git
cd retroplex

# Create build directory
mkdir build
cd build

# Configure
cmake ..

# Build all platforms
cmake --build . --target all_platforms
```

ROMs will be generated in `build/roms/`, with intermediate assembly under `build/asm/`.

## Individual Platform Targets

Build specific platforms:

```bash
cmake --build . --target ti99              # TI-99/4A
cmake --build . --target coleco            # ColecoVision
cmake --build . --target msx_asc16         # MSX (ASCII 16K)
cmake --build . --target msx_konami        # MSX (Konami)
cmake --build . --target nabu              # NABU
cmake --build . --target sg1000            # SG-1000/SC-3000
cmake --build . --target creativision      # CreatiVision (not enabled by default)
```

Enabled targets are listed in [`project-config.cmake`](project-config.cmake). The others have to be enabled there first.

## Build Options

```bash
# Use existing tools instead of building from source
cmake .. -DBUILD_TOOLS_FROM_SOURCE=OFF
```

## Continuous integration

GitHub Actions workflows under [`.github/workflows/`](.github/workflows/) build on Windows, Linux, and macOS for every push, pull request, and manual dispatch. Each run uploads the produced ROMs as an artifact named `retroplex_<version>_<os>`.

## Build Pipeline & Tooling

The build is glob-driven - drop a file into the right directory and it is picked up automatically on the next CMake run (via `CONFIGURE_DEPENDS` globs). There are three automatic pipelines:

### 1. GPU assembly - `src/gpu/**/*.a99`

Any `.a99` file anywhere under `src/gpu/` is run through the full GPU pipeline:

```
 .a99  --[xas99]-->  .bin  --[bin2cvb]-->  .bin.bas  --[pletter]-->  .bin.pletter.bas
```

- **xas99** (from [XDT99](https://github.com/endlos99/xdt99)) assembles TMS9900 source to a raw binary.
- **`tools/bin2cvb.py`** wraps the binary as CVBasic `DATA BYTE` rows so it can be embedded in the cart.
- **`tools/cvpletter.py`** runs the payload through Pletter compression and emits a `.pletter.bas` that unpacks at runtime.

Outputs land in `src/gen/gpu/` (gitignored). They're regenerated whenever the source `.a99` changes. This is how the game engine (gameloop, scrolling, moving objects, renderers) gets shipped into the cartridge and uploaded to VRAM for the F18A/PICO9918 GPU to execute.

### 2. Pletter-compressed assets - `src/pletter/*.bas`

Any `.bas` file in `src/pletter/` is treated as uncompressed `DATA BYTE` payload and run through Pletter:

```
 file.bas  --[pletter]-->  file.pletter.bas
```

Outputs land in `src/gen/pletter/` (gitignored). This is where tile sheets, sprites, palettes, the status panel, font bitmaps, and the level pack are compressed before being linked into the ROM.

### 3. Platform ROMs - `src/*.bas` and `src/data/*.bas`

These `.bas` files (CVBasic source for the host CPU, and its uncompressed data) are compiled by CVBasic into platform-specific assembly, then assembled and linked into cartridges for each enabled target. The TI-99 pipeline additionally runs `linkticart.py` to produce a properly headered cartridge, auto-detecting banked vs non-banked builds.

### External toolchains (auto-fetched)

CMake fetches and builds the required toolchains on first configure. You don't need to install anything by hand:

- **[CVBasic](https://github.com/visrealm/CVBasic)** - Oscar Toledo G.'s BASIC-like cross-compiler; the host CPU language.
- **[gasm80](https://github.com/visrealm/gasm80)** - Z80/6502/TMS9900 assembler used by CVBasic's output.
- **[XDT99](https://github.com/endlos99/xdt99)** - TI-99 developer toolkit (provides `xas99` and `linkticart`).
- **[Pletter](https://github.com/nanochess/Pletter)** - LZ-family compressor with a small unpacker suitable for 8-bit machines.

### Helper scripts under `tools/`

- `cvpletter.py` - wraps Pletter to operate on CVBasic `DATA BYTE` sections.
- `netbanks.py` - packs the NABU's levels into the `.dat` it reads through its network adapter.
- `bin2cvb.py` - converts a raw binary into a CVBasic `DATA BYTE` block.
- `bmpfont2cvb.py` - converts a bitmap font PNG into CVBasic data.
- `levels_dat_to_bas.py` - converts a Supaplex `LEVELS.DAT` into a `.bas` that the pletter pipeline can compress.
- `panel_to_bas.py`, `slurp_to_bas.py`, `menu_to_bas.py` - convert the status panel, slurp animation and menu PNGs in `res/`.
- `loading_to_bas.py` - makes the loading screen from the game's own patterns.
- `help_to_bas.py` - converts the help screen's layout, `res/help.txt`.
- `midi_to_music.py` - converts `res/music.mid` into CVBasic `MUSIC` statements.
- `manual_to_pdf.py` - makes `MANUAL.pdf` from `MANUAL.md`. Use `--light` for one which takes less ink to print. Not part of the build, so run it after changing the booklet. Needs Python-Markdown, and Edge or Chrome.
- `a99lint.py` / `cvblint.py` - lightweight linters for TMS9900 assembly and CVBasic sources.

### Adding new content

- **New GPU code:** create a `.a99` file anywhere under `src/gpu/` - no CMake edits required.
- **New compressed asset:** drop a `.bas` file into `src/pletter/` - no CMake edits required.
- **New platform target:** add it to `ENABLED_TARGETS` in `project-config.cmake`.

## Repository Layout

- `src/*.bas` - CVBasic sources compiled for the host CPU (TMS9900 / Z80 / 6502 depending on target): boot, loader, menu, help, audio, input, saving, level unpacking
- `src/data/` - data which isn't compressed: the music, animation frames, and which bank each level is in
- `src/gpu/*.a99` - TMS9900 assembly that runs on the F18A/PICO9918 GPU
- `src/gpu/game/` - gameplay engine: game loop, scrolling, movement, rendering
- `src/gpu/game/moving/` - per-object behaviour (Murphy, zonks, infotrons, sniksnaks, electrons, orange disks, explosions, bugs)
- `src/gpu/game/render/` - sprite, tile, and text rendering
- `src/pletter/` - compressed asset sources (tiles, sprites, palette, panel, menu, help, levels, fonts)
- `src/lib/` - CVBasic runtime prologues/epilogues
- `res/` - game assets: `LEVELS.DAT`, Magellan tile/sprite sheets, palettes, panel and menu graphics, help text, music
- `tools/` - helper scripts: `cvpletter.py`, `bin2cvb.py`, asset converters, linters
- `docs/` - pictures for the [instruction booklet](MANUAL.md), and design spreadsheets (VRAM map, tile map, object state encoding)
- `.vscode/extensions/` - syntax highlighting for CVBasic and TMS9900 assembly
- `CMakeLists.txt` + `visrealm_cvbasic.cmake` - build system
- `project-config.cmake` - enabled targets and project metadata
