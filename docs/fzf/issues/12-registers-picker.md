# 12: Registers picker

**What to build:** `registers()` opens a picker over the numbered registers, and choosing one yanks its value to the unnamed and clipboard registers.

**Blocked by:** 09 (Script bridge and entry parsing)

**Status:** ready-for-agent

- [ ] `registers()` lists numbered registers with newlines shown as the internal placeholder
- [ ] the pick sets the unnamed and `+` registers to that value
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the listed entries and the resulting register contents
- [ ] `make test`, `make lint`, `make format` pass
