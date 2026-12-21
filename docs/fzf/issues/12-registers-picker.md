# 12: Registers picker

**What to build:** `registers()` opens a picker over the numbered registers, and choosing one yanks its value to the unnamed and clipboard registers. The picker adds no fzf flags of its own; the caller passes preview and action options, referencing the bundled `get_registers` script through `script()`.

**Blocked by:** 09 (Script bridge and entry parsing)

**Status:** resolved

- [x] `registers()` lists numbered registers with newlines shown as the internal placeholder
- [x] the pick sets the unnamed and `+` registers to that value
- [x] the picker is exported, its README section and regenerated vimdoc
- [x] tests assert the listed entries, the resulting register contents and caller options
- [x] `make test`, `make lint`, `make format` pass
