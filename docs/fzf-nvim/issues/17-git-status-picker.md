# 17: Git status picker

**What to build:** `git_status()` opens a multi-select picker over `git status --short --untracked-files`, previewing the file's diff, and edits the pick or fills the quickfix list; a bind restores and cleans the file under the cursor and reloads.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `git_status()` lists git status entries and shows only the path column as the display and accept field
- [ ] the preview renders the file's diff; a missing `bat` warns without blocking the picker
- [ ] one pick edits the file and moves to its first changed hunk; several open in the quickfix list
- [ ] `ctrl-x` restores and cleans the file under the cursor and reloads the status list
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests use a real temporary git repository and assert the listing, the edit and the delete-and-reload
- [ ] `make test`, `make lint`, `make format` pass
