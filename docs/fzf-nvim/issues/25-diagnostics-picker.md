# 25: Diagnostics picker

**What to build:** `diagnostics()` opens a multi-select picker over the buffer's diagnostics with a source preview; one pick jumps to the position, several open in the quickfix list.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `diagnostics()` lists the current buffer's diagnostics with file, line, column, severity and message
- [ ] the preview shows the file at that line; a missing `bat` warns without blocking the picker
- [ ] one pick jumps to the position; several open in the quickfix list
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests seed diagnostics and assert the listing and both sinks
- [ ] `make test`, `make lint`, `make format` pass
