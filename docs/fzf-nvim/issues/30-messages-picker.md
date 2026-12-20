# 30: Messages picker

**What to build:** `messages()` opens a picker over the message history; the pick puts that message on the command line and, when it names a file and line, jumps there.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `messages()` lists message history entries in order
- [ ] the pick puts the message on the command line and jumps to a file and line the message names
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the listing and the effect of the pick
- [ ] `make test`, `make lint`, `make format` pass
