# 15: Quickfix stack picker

**What to build:** `quickfix_stack()` opens a picker over the quickfix stack, and choosing a list makes it current and reopens the quickfix window.

**Blocked by:** 09 (Script bridge and entry parsing)

**Status:** ready-for-agent

- [ ] `quickfix_stack()` lists each list by number, title, size and first item
- [ ] the pick makes that list current and opens the quickfix window
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the stack listing and the current list after the pick
- [ ] `make test`, `make lint`, `make format` pass
