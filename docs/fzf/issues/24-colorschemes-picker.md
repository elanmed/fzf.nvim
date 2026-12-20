# 24: Colorschemes picker

**What to build:** `colorschemes()` opens a picker over the installed colorschemes; the pick applies one.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `colorschemes()` lists the colorschemes Neovim reports as available
- [ ] the pick sets the colorscheme
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the listing and the colorscheme after the pick
- [ ] `make test`, `make lint`, `make format` pass
