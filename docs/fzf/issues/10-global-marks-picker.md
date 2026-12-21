# 10: Global marks picker

**What to build:** `global_marks()` opens a picker over the global marks inside the working directory and jumps to the marked file and line; one entry jumps there, many open in the quickfix list. The picker adds no fzf flags of its own; the caller passes preview, multi-select and action options, referencing the shipped `delete_mark` and `global_marks` scripts through `script()`.

**Blocked by:** 09 (Script bridge and entry parsing)

**Status:** resolved

- [x] `global_marks()` lists only uppercase marks whose file is inside the working directory, as name, line and relative path
- [x] a single pick jumps to the file and line; several picks open the quickfix list
- [x] the picker is exported, its README section and regenerated vimdoc
- [x] tests drive the picker with the fake fzf and assert the jump, the quickfix list and caller options
- [x] `make test`, `make lint`, `make format` pass
