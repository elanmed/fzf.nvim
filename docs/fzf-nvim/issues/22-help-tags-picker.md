# 22: Help tags picker

**What to build:** `help_tags()` opens a picker over the help tags of the runtime's help files; the pick opens that help entry.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `help_tags()` lists help tags with their file and body preview
- [ ] the pick opens the chosen help entry
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the listing and the opened help entry
- [ ] `make test`, `make lint`, `make format` pass
