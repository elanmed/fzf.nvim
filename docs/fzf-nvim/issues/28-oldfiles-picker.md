# 28: Oldfiles picker

**What to build:** `oldfiles()` opens a multi-select picker over recently used files; one pick edits the file, several open in the quickfix list.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `oldfiles()` lists the recent files Neovim remembers, as relative paths where possible
- [ ] one pick edits the file; several open in the quickfix list
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the listing and the sink
- [ ] `make test`, `make lint`, `make format` pass
