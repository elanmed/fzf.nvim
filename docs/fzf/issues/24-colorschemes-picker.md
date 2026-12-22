# 24: Colorschemes picker

**What to build:** `colorschemes()` opens a picker over the installed colorschemes; the pick applies one.

**Blocked by:** 08 (Picker core and test harness)

**Status:** resolved

- [x] `colorschemes()` lists the colorschemes Neovim reports as available
- [x] the pick sets the colorscheme
- [x] the picker is exported, its README section and regenerated vimdoc
- [x] tests assert the listing and the colorscheme after the pick
- [x] `make test`, `make lint`, `make format` pass
