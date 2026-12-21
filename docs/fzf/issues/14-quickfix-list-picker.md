# 14: Quickfix list picker

**What to build:** `quickfix_list()` closes the quickfix window and opens a picker over the current quickfix list and jumps or fills the quickfix list from the picks, shipping no default fzf flags.

**Blocked by:** 09 (Script bridge and entry parsing)

**Status:** resolved

- [x] `quickfix_list()` lists the current quickfix entries as file, line, column and text
- [x] the picker ships no default fzf flags, so the preview and multi-select are the caller's
- [x] one pick jumps to the file and position; several open in the quickfix list
- [x] the picker is exported, its README section and regenerated vimdoc
- [x] tests assert the listed entries, the caller options pass-through and the jump
- [x] `make test`, `make lint`, `make format` pass
