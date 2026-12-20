# 14: Quickfix list picker

**What to build:** `quickfix_list()` closes the quickfix window and opens a multi-select picker over the current quickfix list, previewing each entry's file around its line, and jumps or fills the quickfix list from the picks.

**Blocked by:** 09 (Script bridge and entry parsing)

**Status:** ready-for-agent

- [ ] `quickfix_list()` lists the current quickfix entries as file, line, column and text
- [ ] the preview shows the file at that line, and a missing `bat` warns without blocking the picker
- [ ] one pick jumps to the file and position; several open in the quickfix list
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the listed entries, the preview flag and the jump
- [ ] `make test`, `make lint`, `make format` pass
