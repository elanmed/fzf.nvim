# 13: Command history picker

**What to build:** `command_history()` opens a picker over recent command-line history, fed by the bundled `get_command_history` script, and re-runs the chosen command. The picker adds no fzf flags of its own; the caller passes preview and action options.

**Blocked by:** 08 (Picker core and test harness)

**Status:** resolved

- [x] `command_history()` lists the most recent command-line history entries, newest first, via the `get_command_history` script
- [x] the pick re-runs the chosen command in the command line
- [x] the picker is exported, its README section and regenerated vimdoc
- [x] tests assert the entries shown, the command re-run and caller options
- [x] `make test`, `make lint`, `make format` pass
