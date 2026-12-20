# 05: Public surface: functions, Plug maps, commands, config schema

Type: grilling
Status: open
Blocked by: None (can start immediately)

## Question

Settle the exact names and shapes the spec will publish:

- Functions exported from `require("fzf")` — one per picker (`marks()`, `buffers()`, `registers()`, `cmd_history()`, `git_status()`, `quickfix_list()`, `quickfix_stack()`, `lines()`, `replay()`, `rg(opts)`), plus `setup()` and whatever installs the `vim.ui.select` override.
- `<Plug>` map names and user command names (or whether commands exist at all).
- The `vim.g["fzf-nvim"]` schema: default fzf flags, height defaults, per-picker overrides, `rg` flags, and how `rg`'s several config-keyed variants (`<leader>a`, `zi`, `o`, `zo`) are expressed as `rg(opts)` calls.
