# 18: ripgrep picker

**What to build:** `rg(opts)` opens a full-height picker that searches the project with ripgrep, switches between ripgrep mode and fzf filtering on `ctrl-r`/`ctrl-f`, and accepts preset flags, an initial query, result filters and a start binding through `opts`. Choosing one result jumps to the file's line and column; several open in the quickfix list.

**Blocked by:** 08 (Picker core and test harness)

**Status:** resolved

- [x] `rg()` reloads results per keystroke, debounced, and toggles between ripgrep and fzf modes with the query preserved
- [x] `opts` accepts preset flags, an initial query, include/exclude result patterns and a start binding; each existing search entry point is expressible as one call
- [x] a missing `rg` warns and opens no window; the preview stays the caller's, so `bat` is never checked
- [x] one pick jumps to the file's line and column; several open in the quickfix list
- [x] the picker is exported, its README section and regenerated vimdoc
- [x] tests cover the built command, the mode toggle and the sink
- [x] `make test`, `make lint`, `make format` pass
