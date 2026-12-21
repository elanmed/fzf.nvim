# 09: Script bridge and entry parsing

**What to build:** A picker can be fed by a headless Neovim script that the plugin ships: the parent resolves the script's path, spawns it with the server name and a JSON blob of per-call config, and the child pulls state from the parent over the socket and writes entries to stdout. `script(path, config)` returns that same command for a path the user supplies or a bundled script name, with optional config merged into the JSON. One shared helper parses entries by field index for a per-call delimiter.

**Blocked by:** 08 (Picker core and test harness)

**Status:** resolved

- [x] bundled scripts resolve from the plugin's own runtime files and run as plain `nvim -l <path> <servername> '<json>'` — no `--clean`, `-u NONE`, `-i NONE` or `--headless` (each is redundant under `-l`, and `--clean` costs ~4 ms)
- [x] a script's stdout lines become the picker's entries; content containing the delimiter or newlines is sanitized at the source
- [x] `script(path, config)` returns the command string with the servername filled in and the path shell-escaped; it resolves user paths or bundled script names and merges optional config
- [x] the shared parse helper splits an entry by the picker's delimiter and returns fields by index
- [x] tests cover the script resolution, the argv shape and the parser; the spawn is stubbed at the process boundary
- [x] `make test`, `make lint`, `make format` pass
