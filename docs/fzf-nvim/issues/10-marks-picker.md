# 10: Marks picker

**What to build:** `marks()` opens a multi-select picker over the global marks inside the working directory, previewing and jumping to the marked file and line; one entry jumps there, many open in the quickfix list. `ctrl-x` deletes the mark under the cursor and reloads the source.

**Blocked by:** 09 (Script bridge and entry parsing)

**Status:** ready-for-agent

- [ ] `marks()` lists only uppercase marks whose file is inside the working directory, as name, line and relative path
- [ ] a single pick jumps to the file and line; several picks open the quickfix list
- [ ] `ctrl-x` deletes the mark and refreshes the list
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests drive the picker with the fake fzf and assert the jump, the quickfix list and the delete action
- [ ] `make test`, `make lint`, `make format` pass
