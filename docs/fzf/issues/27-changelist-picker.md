# 27: Changelist picker

**What to build:** `changelist()` opens a picker over the current buffer's changelist; the pick jumps to that change.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `changelist()` lists the buffer's changelist entries as line numbers and text
- [ ] the pick moves the cursor to that position
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the listing and the resulting cursor
- [ ] `make test`, `make lint`, `make format` pass
