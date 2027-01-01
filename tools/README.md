# Tools

Utility scripts used by the RetroPLEX build pipeline and asset authoring workflow:

- `cvpletter.py` - compress CVBasic `DATA BYTE` sections with Pletter and emit `.pletter.bas` files.
- `netbanks.py` - pack the NABU's levels into the banks of a file it reads through its network adapter.
- `bin2cvb.py` - convert binary blobs to CVBasic `DATA BYTE` declarations.
- `bmpfont2cvb.py` - convert a bitmap font PNG into a CVBasic `DATA BYTE` block.
- `levels_dat_to_bas.py` - convert a Supaplex `LEVELS.DAT` file into a CVBasic source that the pletter pipeline can compress.
- `panel_to_bas.py` - convert the status panel, `res/panel_128.png`.
- `slurp_to_bas.py` - convert the slurp animation, `res/slurp.png`.
- `menu_to_bas.py` - convert the menu, `res/menu.png`.
- `loading_to_bas.py` - make the loading screen from the game's own patterns.
- `help_to_bas.py` - convert the help screen's layout, `res/help.txt`.
- `midi_to_music.py` - convert `res/music.mid` to CVBasic `MUSIC` statements.
- `manual_to_pdf.py` - make `MANUAL.pdf` from `MANUAL.md`.
- `a99lint.py` - lightweight linter for TMS9900 (`.a99`) assembly.
- `cvblint.py` - lightweight linter for CVBasic (`.bas`) sources.

Licensed under MIT (see headers).
