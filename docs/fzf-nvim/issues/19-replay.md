# 19: Replay the last picker

**What to build:** `replay()` reopens the last picker with its previous query restored, and warns when there is nothing to replay.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `replay()` reopens the last picker with its query prefilled from the previous run
- [ ] the reopened picker keeps the height and sink of the original
- [ ] `replay()` with no previous picker warns with the plugin prefix and opens no window
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the window, the restored query and the warning
- [ ] `make test`, `make lint`, `make format` pass
