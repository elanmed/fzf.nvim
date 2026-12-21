# 05: Public surface: functions, Plug maps, commands, config schema

Type: grilling
Status: resolved
Blocked by: None (can start immediately)

## Question

Settle the exact names and shapes the spec will publish:

- Functions exported from `require("fzf")` — one per picker (`global_marks()`, `buffers()`, `registers()`, `cmd_history()`, `git_status()`, `quickfix_list()`, `quickfix_stack()`, `lines()`, `replay()`, `rg(opts)`), plus `setup()` and whatever installs the `vim.ui.select` override.
- `<Plug>` map names and user command names (or whether commands exist at all).
- The `vim.g["fzf-nvim"]` schema: default fzf flags, height defaults, per-picker overrides, `rg` flags, and how `rg`'s several config-keyed variants (`<leader>a`, `zi`, `o`, `zo`) are expressed as `rg(opts)` calls.

## Answer

No global config and no `setup()`: every picker is a plain function taking an opts table the caller composes.

- **Functions** exported from `require("fzf")`: `open(opts)` (the core: `{ source, options, height, sink, sinklist }`), `global_marks()`, `buffers()`, `registers()`, `command_history()`, `git_status()`, `quickfix_list()`, `quickfix_stack()`, `buffer_lines()`, `rg(opts)`, `replay()`, `ui_select(items, opts, on_choice)`, `script(path)` (the resolved script command string; see the map's actions decision).
- **Options**: no `vim.g["fzf-nvim"]` table. A picker's opts table (`options` = extra fzf flags, `height` = fraction of the editor height from `0` to `1`) merges over that picker's own defaults; users compose the tables themselves.
- **No `<Plug>` maps**: pickers are functions taking opts tables, so users bind them directly and can pass args; `plugin/fzf.lua` defines nothing.
- **No user command**: no `:Fzf`.
- **`vim.ui.select`**: an ordinary exported function; the user assigns `vim.ui.select = require("fzf").ui_select`.
- **Naming calls**: `buffer_lines` (not bare `lines`), `git_status` (it reads `git status --short`, not a diff), `command_history` (not `cmd_history`).
