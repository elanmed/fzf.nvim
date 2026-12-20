# 11: Buffers picker

**What to build:** `buffers()` opens a multi-select picker over the listed, loaded buffers inside the working directory; picking jumps to the file, and `ctrl-x` deletes the buffer and reloads.

**Blocked by:** 09 (Script bridge and entry parsing)

**Status:** ready-for-agent

- [ ] `buffers()` lists listed, loaded buffers as relative paths, skipping unnamed ones
- [ ] one pick edits the file; several open in the quickfix list
- [ ] `ctrl-x` deletes the buffer under the cursor and refreshes the list
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the jump, the quickfix list and the delete action
- [ ] `make test`, `make lint`, `make format` pass
