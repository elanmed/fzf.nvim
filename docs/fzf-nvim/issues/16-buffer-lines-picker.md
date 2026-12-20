# 16: Buffer lines picker

**What to build:** `buffer_lines()` opens a picker over the current buffer's lines that also captures the query, and moves the cursor to the picked line — at the first fuzzy match when there is a query.

**Blocked by:** 09 (Script bridge and entry parsing)

**Status:** ready-for-agent

- [ ] `buffer_lines()` lists the current buffer's lines as line number and text, with the query printed on selection
- [ ] with an empty query the cursor moves to the start of the picked line; with a query it moves to the first fuzzy match in the file name field
- [ ] picking without a line leaves the cursor alone
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the listed lines and the resulting cursor position
- [ ] `make test`, `make lint`, `make format` pass
