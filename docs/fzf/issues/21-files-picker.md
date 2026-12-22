# 21: Files picker

**What to build:** `files()` opens a picker over tracked and untracked files and edits the pick or fills the quickfix list, shipping no default fzf flags; the preview and multi-select are the caller's.

**Blocked by:** 08 (Picker core and test harness)

**Status:** resolved

- [x] `files()` lists tracked files plus untracked files not ignored by git, one path per entry
- [x] the picker ships no default fzf flags, so the preview and multi-select are the caller's
- [x] one pick edits the file; several open in the quickfix list
- [x] the picker and `get_files` are exported, listed in the README, and in regenerated vimdoc
- [x] tests use a real temporary git repository and assert the listing and the sink
- [x] `make test`, `make lint`, `make format` pass
