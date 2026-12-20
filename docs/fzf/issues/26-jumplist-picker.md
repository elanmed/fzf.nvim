# 26: Jumplist picker

**What to build:** `jumplist()` opens a picker over the current window's jumplist; the pick jumps back to that position.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `jumplist()` lists the window's jumplist entries as relative paths and line numbers
- [ ] the pick moves the cursor to that position
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the listing and the resulting cursor
- [ ] `make test`, `make lint`, `make format` pass
