# 18: ripgrep picker

**What to build:** `rg(opts)` opens a full-height picker that searches the project with ripgrep, switches between ripgrep mode and fzf filtering on `ctrl-r`/`ctrl-f`, and accepts preset flags, an initial query, result filters and a start binding through `opts`. Choosing one result jumps to the file's line and column; several open in the quickfix list.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `rg()` reloads results per keystroke, debounced, and toggles between ripgrep and fzf modes with the query preserved
- [ ] `opts` accepts preset flags, an initial query, include/exclude result patterns and a start binding; each existing search entry point is expressible as one call
- [ ] the preview shows the file at the matched line; a missing `rg` or `bat` warns without blocking the picker
- [ ] one pick jumps to the file's line and column; several open in the quickfix list
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests cover the built command, the mode toggle and the sink
- [ ] `make test`, `make lint`, `make format` pass
