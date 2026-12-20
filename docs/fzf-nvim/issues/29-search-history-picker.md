# 29: Search history picker

**What to build:** `search_history()` opens a picker over recent search patterns; the pick leaves the pattern on the search line.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `search_history()` lists recent search history entries, newest first
- [ ] the pick puts the chosen pattern on the search prompt
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the listing and the search line after the pick
- [ ] `make test`, `make lint`, `make format` pass
