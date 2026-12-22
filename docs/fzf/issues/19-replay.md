# 19: Replay the last picker

**What to build:** `replay()` reopens the last picker with its previous query restored, and warns when there is nothing to replay.

**Blocked by:** 08 (Picker core and test harness)

**Status:** resolved

- [x] `replay()` reopens the last picker with its query prefilled from the previous run
- [x] the reopened picker keeps the height and sink of the original
- [x] `replay()` with no previous picker warns with the plugin prefix and opens no window
- [x] the picker is exported, its README section and regenerated vimdoc
- [x] tests assert the window, the restored query and the warning
- [x] `make test`, `make lint`, `make format` pass
