# 11: Buffers picker

**What to build:** `buffers()` opens a picker over the listed, loaded buffers inside the working directory; one pick edits the file, many open in the quickfix list. The picker adds no fzf flags of its own; the caller passes preview, multi-select and action options, referencing the bundled `delete_buffer` and `get_buffers` scripts through `script()`.

**Blocked by:** 09 (Script bridge and entry parsing)

**Status:** resolved

- [x] `buffers()` lists listed, loaded buffers as relative paths, skipping unnamed ones
- [x] one pick edits the file; several open in the quickfix list
- [x] the picker is exported, its README section and regenerated vimdoc
- [x] tests assert the listing, the jump, the quickfix list and caller options
- [x] `make test`, `make lint`, `make format` pass
