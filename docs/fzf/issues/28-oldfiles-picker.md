# 28: Oldfiles picker

**What to build:** `oldfiles()` opens a picker over recently used files; one pick edits the file, several open in the quickfix list, shipping no default fzf flags.

**Blocked by:** 08 (Picker core and test harness)

**Status:** resolved

- [x] `oldfiles()` lists the recent files Neovim remembers, as relative paths where possible
- [x] the picker ships no default fzf flags
- [x] one pick edits the file; several open in the quickfix list
- [x] the picker and `get_oldfiles` are exported, listed in the README, and in regenerated vimdoc
- [x] tests assert the listing and the sink
- [x] `make test`, `make lint`, `make format` pass

## Comments

- Resolved with the picker shipping no default fzf flags: multi-select is the caller's, so the original "multi-select picker" wording dropped out of the criteria.
