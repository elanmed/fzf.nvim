# 29: Search history picker

**What to build:** `search_history()` opens a picker over recent search patterns; the pick leaves the pattern on the search line. The picker adds no fzf flags of its own.

**Blocked by:** 08 (Picker core and test harness)

**Status:** resolved

- [x] `search_history()` lists recent search history entries, newest first
- [x] the pick puts the chosen pattern on the search prompt
- [x] the picker and `get_search_history` are exported, listed in the README, and in regenerated vimdoc
- [x] tests assert the listing and the search line after the pick
- [x] `make test`, `make lint`, `make format` pass

## Comments

- Criterion 3 named the `get_search_history` script alongside the picker: the script is referenceable through `script()` like every other bundled script.
