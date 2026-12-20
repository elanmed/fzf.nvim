# 21: Files picker

**What to build:** `files()` opens a multi-select picker over tracked and untracked files with a file preview; one pick edits the file, several open in the quickfix list.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `files()` lists tracked files plus untracked files not ignored by git
- [ ] the preview shows the file; a missing `bat` warns without blocking the picker
- [ ] one pick edits the file; several open in the quickfix list
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests use a real temporary git repository and assert the listing and the sink
- [ ] `make test`, `make lint`, `make format` pass
