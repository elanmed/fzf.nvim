# 13: Command history picker

**What to build:** `command_history()` opens a picker over recent command-line history, fed from an in-process list (no script), and re-runs the chosen command.

**Blocked by:** 08 (Picker core and test harness)

**Status:** ready-for-agent

- [ ] `command_history()` lists the most recent command-line history entries, newest first, without spawning a script
- [ ] the pick re-runs the chosen command in the command line
- [ ] the picker is exported, has its `<Plug>` map, its README section and regenerated vimdoc
- [ ] tests assert the entries shown and the command left on the command line
- [ ] `make test`, `make lint`, `make format` pass
