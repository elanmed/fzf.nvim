# 17: Git status picker

**What to build:** `git_status()` opens a picker over `git status --short --untracked-files` and edits the pick or fills the quickfix list, shipping no default fzf flags; the restore-and-clean action is a bundled script the user binds.

**Blocked by:** 08 (Picker core and test harness)

**Status:** resolved

- [x] `git_status()` lists git status entries as `status|path` and ships no default fzf flags
- [x] one pick edits the file and moves to its first changed hunk; several open in the quickfix list
- [x] `restore_git_file` restores a tracked file and cleans an untracked one, so the user can bind it
- [x] the picker and the script are exported, listed in the README, and in regenerated vimdoc
- [x] tests use a real temporary git repository and assert the listing, the edit and the script
- [x] `make test`, `make lint`, `make format` pass
