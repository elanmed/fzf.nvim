# fzf.nvim: spec

## Problem Statement

The fzf pickers live inside one Neovim config as a module: every picker is a hardwired keymap, the core (a floating terminal running `fzf`, fed by a source and handing its choice to a sink) is entangled with config-only helpers and codebase-specific paths, and none of it has tests or documentation. Only the config's owner can use it, and changing it is risky.

## Solution

A plugin, `fzf.nvim`, exposing those pickers as plain Lua functions anyone can call and bind. Calling a picker opens a floating terminal window running `fzf` over a source of entries and applies the chosen entries to a sink. Sources are in-process lists, shell commands, or headless Neovim scripts that report state back to the parent over RPC. Users pass their own option tables; the plugin ships no keymaps, no global config and no user commands.

## User Stories

1. As a Neovim user, I want to open a picker with a function call, so that I can bind it to whatever key I like
2. As a Neovim user, I want picker functions to take options, so that I can pass my own flags when I bind them
3. As a Neovim user, I want to pick from my global marks, so that I can jump to a marked file and line
4. As a Neovim user, I want to pass my own fzf options to each picker, so that preview, multi-select and action binds stay mine
5. As a Neovim user, I want to pick from my buffers, so that I can jump to an open file
6. As a Neovim user, I want to delete a buffer from inside the buffers picker, so that the buffer list stays clean
7. As a Neovim user, I want to pick a register and have its value yanked to the unnamed and clipboard registers, so that I can paste it anywhere
8. As a Neovim user, I want to pick from my command history and re-run it, so that I don't retype long commands
9. As a Neovim user, I want to pick from the current quickfix list, so that I can jump to one of many errors
10. As a Neovim user, I want to pick from the quickfix stack, so that I can return to an earlier list
11. As a Neovim user, I want to pick a line of the current buffer, so that I can jump to it
12. As a Neovim user, I want to pick a changed file from git status with a diff preview, so that I can review what I changed
13. As a Neovim user, I want to search my project with ripgrep through fzf, switching between fzf filtering and ripgrep mode, so that I can find code fast
14. As a Neovim user, I want to search with flags preset (case-sensitivity, fixed strings, excludes) from different entry points, so that each search starts in the right mode
15. As a Neovim user, I want to reopen the last picker with its query preserved, so that I can refine a search
16. As a Neovim user, I want `vim.ui.select` routed through fzf, so that any plugin's select prompt looks and behaves like my other pickers
17. As a Neovim user, I want multiple selections to open in the quickfix list, so that a pick of many entries is actionable
18. As a Neovim user, I want a single selection to jump straight to the file and position, so that the common case is one keystroke
19. As a Neovim user, I want to compose my own picker from `open` with my own source, options and sink, so that one-off pickers need no copy-paste
20. As a Neovim user, I want a `script(path, config)` helper that builds the headless-Neovim command for a script I supply or a bundled script name, so that both can join the pipeline
21. As a Neovim user, I want a plain flag like `--bind='shift-tab:down+deselect'` to just work in my options, so that raw fzf features stay reachable
22. As a Neovim user, I want a clear warning when `fzf`, `rg` or `bat` is missing, so that a broken environment says so
23. As a Neovim user, I want `:checkhealth fzf` to report those binaries, so that I can diagnose setup in one place
24. As a Neovim user, I want the plugin to warn instead of opening an empty window when a required binary is missing, so that failures are legible
25. As a Neovim user, I want aborting a picker to do nothing at all, so that expected cancellation is silent
26. As a Neovim user, I want a script failure to notify with the stderr excerpt, so that a broken script is diagnosable
27. As a Neovim user, I want to pick files (`git ls-files` plus untracked), so that open-by-path is one picker away
28. As a Neovim user, I want to pick help tags, keymaps, colorschemes, diagnostics, jumplist entries, changelist entries, oldfiles, search history and messages, so that the plugin covers the lookups I do daily
29. As the plugin's author, I want one test file per source file driving real behaviour, so that the port is safe to change
30. As the plugin's author, I want each picker documented in the README and vimdoc, so that the API is discoverable
31. As the plugin's author, I want the config to cut over to the plugin in one step at the end, so that there are never two fzf stacks live

## Implementation Decisions

- **Shape**: a single-file Lua plugin whose module is `fzf`; headless scripts ship as runtime files; a `health` module backs `:checkhealth fzf`.
- **Surface**: exported functions — `open(opts)` (the core), one function per picker (`global_marks`, `local_marks`, `buffers`, `registers`, `command_history`, `git_status`, `quickfix_list`, `quickfix_stack`, `buffer_lines`, `files`, `help_tags`, `keymaps`, `colorschemes`, `rg(opts)`, `replay()`), `ui_select(items, opts, on_choice)`, `script(path, config)`, and `parse_entry(entry, delimiter)`. No `setup()`, no global config table, no user commands, and no `<Plug>` maps — pickers take opts tables (replay takes none), so users bind the functions directly.
- **Options**: every picker takes an opts table (`options`, `height` as a fraction `0`–`1` of the editor height) carrying the picker flags then the caller's flags last; the plugin ships no default fzf flags beyond the bind that records the query for `replay()`; caller `options` are raw shell strings, and the plugin escapes only what it builds.
- **Core infrastructure (kept)**: a bottom-anchored floating window with a terminal buffer running `fzf` via `jobstart`, resized on `VimResized`; the chosen lines go to `sink` (one entry) or `sinklist` (many), and `on_abort` fires when nothing is chosen; replay state is remembered between calls unless the caller opts out.
- **Script bridge**: the parent resolves its bundled scripts with `nvim_get_runtime_file()` and passes the absolute path; a child is `nvim -l <script> <servername> '<json>'` — `arg[1]` is the servername, per-call config travels as a JSON blob in the last argument. Children dial the parent over the socket; `script(path, config)` exposes the same command string for user-supplied paths or bundled script names (e.g. `delete_mark`, which defaults to the field-1 placeholder), with optional config merged into the JSON.
- **Entry format**: entries are single-character-delimited lines (default `|`), content sanitized at the source (delimiter and newlines collapsed to an internal placeholder), parsed by field index through one shared helper. `delimiter` is a per-call option threaded into the script, the fzf flag and the parser.
- **Dependencies**: zero Lua dependencies; native APIs only (`vim.async`, `vim.tbl_map`, `vim.async.wrap`). Binaries `fzf`, `rg`, `bat` are checked lazily at picker start with a warning, and reported by `:checkhealth fzf`.
- **Failure modes**: missing binary → warning, no window; abort and empty selections silent; script failure → error with stderr excerpt; replay with nothing to replay → warning. One prefixed notify helper for all of them.
- **Actions are the user's**: no action model; the plugin ships `script(path, config)` and the user composes their own binds and reloads.
- **`vim.ui.select`**: ported as-is — honours `prompt` and `format_item`, ignores `kind`, calls `on_choice(nil)` on abort.
- **Docs**: per picker — a README section, vimdoc regenerated locally. No CI.
- **Cutover**: the config keeps its current module until the port is complete, then one final change deletes it and rebinds to the plugin.
- **Perf**: measured first — every picker opens in ~20 ms regardless of source, so fzf startup and the terminal paint dominate. v1 takes only the flag cleanup: bundled scripts spawn as plain `nvim -l <script> <servername> '<json>'`; no persistent worker.

## Testing Decisions

- A good test asserts observable behavior: window configuration, the open user event, buffer contents, sink dispatch, notifications, quickfix contents, cursor position — never internal calls.
- Boundaries are stubbed: the fzf process, the script spawn, the notify function, the binary checks. A fake `fzf` executable on the test `PATH` drives the whole source→sink pipeline deterministically, so script spawning, quoting and sink dispatch are covered end to end without fzf's TUI.
- Pure helpers (option building, entry parsing, sink formatting) are tested in-process; anything touching buffers, windows, options or autocommands runs in a child Neovim, restarted per case.
- Tests mirror the single source file; `make test`, `make lint` and `make format` must pass on every ticket.

## Out of Scope

- Pickers needing a new source kind or sink: LSP symbols/references, git commits/branches/stash, windows, commands.
- The git-hunk quickfix builders and the codebase-specific path helpers — they stay in the user's config.
- Publishing or releasing the plugin, and CI.

## Further Notes

- Prior decisions and their reasoning live in the map at `docs/fzf/map.md`, each linking the ticket that holds its detail.
- The research on headless-script invocation and startup cost is in `docs/fzf/research/headless-scripts-and-rpc-patterns.md`.
