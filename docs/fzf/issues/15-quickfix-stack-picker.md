# 15: Quickfix stack picker

**What to build:** `quickfix_stack()` opens a picker over the quickfix stack, and choosing a list makes it current and reopens the quickfix window.

**Blocked by:** 09 (Script bridge and entry parsing)

**Status:** resolved

- [x] `quickfix_stack()` lists each list by number, title, size and first item
- [x] the pick makes that list current and opens the quickfix window
- [x] the picker is exported, its README section and regenerated vimdoc
- [x] tests assert the stack listing and the current list after the pick
- [x] `make test`, `make lint`, `make format` pass
