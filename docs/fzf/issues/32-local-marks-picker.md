# 32: Local marks picker

**What to build:** `local_marks()` opens a picker over the current buffer's lowercase marks, as name and line; one entry jumps to the line, many open in the quickfix list. The picker adds no fzf flags of its own; the caller passes preview, multi-select and action options.

**Blocked by:** 10 (Global marks picker)

**Status:** resolved

- [x] `local_marks()` lists the current buffer's lowercase marks, as name and line
- [x] a single pick jumps to the line; several picks open the quickfix list
- [x] the picker and `get_local_marks` are exported, listed in the README, and in regenerated vimdoc
- [x] tests drive the picker with the fake fzf and assert the jump, the quickfix list and caller options
- [x] `make test`, `make lint`, `make format` pass

## Comments

- Criterion 3 names the `get_local_marks` script alongside the picker: the script is referenceable through `script()` like every other bundled script.
