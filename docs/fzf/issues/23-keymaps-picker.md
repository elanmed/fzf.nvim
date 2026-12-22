# 23: Keymaps picker

**What to build:** `keymaps()` opens a picker over the mappings of the current mode; the pick puts the mapping's command on the command line.

**Blocked by:** 08 (Picker core and test harness)

**Status:** resolved

- [x] `keymaps()` lists mappings with mode, left-hand side and description
- [x] the pick leaves the mapping's right-hand side ready on the command line
- [x] the picker is exported, its README section and regenerated vimdoc
- [x] tests assert the listing and the command line after the pick
- [x] `make test`, `make lint`, `make format` pass
