# 14: Quickfix list picker

**What to build:** `quickfix_list()` closes the quickfix window and opens a multi-select picker over the current quickfix list, previewing each entry's file around its line, and jumps or fills the quickfix list from the picks.

**Blocked by:** 09 (Script bridge and entry parsing)

**Status:** resolved

- [x] `quickfix_list()` lists the current quickfix entries as file, line, column and text
- [x] the preview shows the file at that line, and a missing `bat` warns without blocking the picker
- [x] one pick jumps to the file and position; several open in the quickfix list
- [x] the picker is exported, its README section and regenerated vimdoc
- [x] tests assert the listed entries, the preview flag and the jump
- [x] `make test`, `make lint`, `make format` pass
