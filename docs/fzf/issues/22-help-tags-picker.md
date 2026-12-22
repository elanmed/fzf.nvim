# 22: Help tags picker

**What to build:** `help_tags()` opens a picker over the help tags of the runtime's help files and opens the chosen help entry, shipping no default fzf flags; the preview is the caller's.

**Blocked by:** 08 (Picker core and test harness)

**Status:** resolved

- [x] `help_tags()` lists every help tag in the runtime as `tag|path`, the path of the help file holding it
- [x] the picker ships no default fzf flags, so the preview is the caller's
- [x] the pick opens the chosen help entry at its tag
- [x] the picker and `get_help_tags` are exported, listed in the README, and in regenerated vimdoc
- [x] tests assert the listing and the opened help entry
- [x] `make test`, `make lint`, `make format` pass
