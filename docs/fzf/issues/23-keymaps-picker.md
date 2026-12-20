# 23: Keymaps picker

**What to build:** `keymaps()` opens a picker over the mappings of the current mode; the pick puts the mapping's command on the command line.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `keymaps()` lists mappings with mode, left-hand side and description
- [ ] the pick leaves the mapping's right-hand side ready on the command line
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the listing and the command line after the pick
- [ ] `make test`, `make lint`, `make format` pass
