# 16: Buffer lines picker

**What to build:** `buffer_lines()` opens a picker over the current buffer's lines that also captures the query, and moves the cursor to the picked line — at the first fuzzy match when there is a query.

**Blocked by:** 09 (Script bridge and entry parsing)

**Status:** resolved

- [x] `buffer_lines()` lists the current buffer's lines as line number and text, shipping no default fzf flags (the caller passes `--print-query` to get the query)
- [x] with an empty query the cursor moves to the start of the picked line; with a query it moves to the first fuzzy match in the file name field
- [x] picking without a line leaves the cursor alone
- [x] the picker is exported, its README section and regenerated vimdoc
- [x] tests assert the listed lines and the resulting cursor position
- [x] `make test`, `make lint`, `make format` pass
