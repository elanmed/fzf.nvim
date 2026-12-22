# 25: Diagnostics picker

**What to build:** `diagnostics()` opens a picker over the current buffer's diagnostics, shipping no default fzf flags — the preview stays the caller's; one pick jumps to the position, several open in the quickfix list.

**Blocked by:** 08 (Picker core and test harness)

**Status:** resolved

- [x] `diagnostics()` lists the current buffer's diagnostics with file, line, column, severity and message
- [x] the picker ships no default fzf flags, so the preview is the caller's
- [x] one pick jumps to the position; several open in the quickfix list
- [x] the picker and `get_diagnostics` are exported, listed in the README, and in regenerated vimdoc
- [x] tests seed diagnostics and assert the listing and both sinks
- [x] `make test`, `make lint`, `make format` pass

## Comments

- Resolved under the settled "no default fzf flags" decision: the preview is the caller's, so the original preview and missing-`bat` criterion is dropped.
