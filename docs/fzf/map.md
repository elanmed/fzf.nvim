# fzf.nvim: map

## Destination

A spec at `docs/fzf/spec.md` for turning the user's `lua/feature_complete/shell_plugins/fzf.lua` (819 lines, in the dotfiles at `/root/.dotfiles/neovim/.config/nvim/`) from a config module into the `fzf.nvim` plugin: what is copied, what is reworked, and why — ready for `/to-tickets`.

## Notes

**Source**: `/root/.dotfiles/neovim/.config/nvim/lua/feature_complete/shell_plugins/fzf.lua` plus `fzf_scripts/` (8 `nvim -l` scripts, `rg.sh`, `git_preview.sh`). The port target is this repo's template scaffold (`lua/fzf/init.lua`).

**Core infra stays**: a floating terminal window running `fzf` via `jobstart { term = true }`, and headless `nvim -l` scripts that talk back to the parent over a socket (`sockconnect` / `rpcrequest`). Everything else is open to review.

**Constraints settled while charting** — decided, don't re-litigate:

- No default keymaps or `<Plug>` maps. The plugin exposes functions taking options; the user binds them and passes args.
- Scope is pickers + the `vim.ui.select` override. The `gl i` / `gl u` git-hunk quickfix builders and the `wf_modules` helpers stay in the user's config.
- Zero Lua deps: the handful of config helpers it needs get inlined on native APIs (`vim.tbl_map`, `vim.async.wrap`, `vim.async.run`). Only the `fzf` (and `rg`) binaries, checked lazily at picker start.
- Single-file plugin: all Lua lives in `lua/fzf/init.lua`; the headless scripts ship as runtime files.
- Tests stub at the boundaries, plus a fake `fzf` executable on the test `PATH` for whole-pipeline coverage.
- Perf is measure-first; the headless `nvim` spawn is the suspected cost.

**Implementation sequencing** (for the spec's ticket split): the first ticket is basic infra + tests; after that, one ticket per picker, each reviewed, committed, and pushed before the next. A picker that needs new infra (e.g. the `rg` pickers) introduces it inside its own ticket. Tickets stay small enough to review as reasonable-size diffs: a picker that outgrows one reviewable diff (e.g. the `rg` variants) splits across tickets, with any extra infra landing in its own ticket first. So the spec must name every picker and give each one observable acceptance criteria, and every ticket must leave `make test` green.

**Skills every session should consult**: `writing-neovim-lua`, `writing-async-neovim-lua`, `testing-neovim-plugins`.

## Decisions so far

- [Git status picker](issues/17-git-status-picker.md): `git_status(opts)` sources the bundled `get_git_status` script (real `git status --short --untracked-files` run through `vim.system`, entries sanitized via `lib.write_entry` as `status|path` with renames reduced to the new path, delimiter in the JSON config) and ships no default fzf flags — the caller composes `--multi`, `--with-nth='{2}'`, the preview and the `ctrl-x` bind; `restore_git_file` (default `path = "{2}"`) restores the tracked file or cleans the untracked one via `git restore` and `git clean`; one pick edits and jumps to the first hunk from `git diff --unified=0`, several fill the quickfix list.
- [ripgrep picker](issues/18-rg-picker.md): `rg(opts)` opens a full-height picker over the bundled `get_rg_results` script (`rg --json` in `vim.system`, matches as `path|line|column|text` via `lib.entry`, sorted by path, line and column, `include`/`exclude` regexes applied with `vim.regex`); the picker owns only the ripgrep-mode machinery — `--with-shell='/bin/sh -c'`, `--disabled`, the prompt, the debounced `change:reload` with the `{q}` query argument before the JSON config, and the `ctrl-f`/`ctrl-r` mode binds that swap the query through per-call `tempname()` files — leaving preview, `--multi` and binds to the caller; `opts` carries `flags`, `query`, `include`, `exclude`, `bind_start`; one pick jumps to the match's line and column, several fill the quickfix list.
- [Replay the last picker](issues/19-replay.md): `open(opts)` remembers the last `FzfOpenOpts` and adds a `change:transform(printf %s {q} > <tempname>)` bind so every query change lands in a per-open temp file; `replay()` reopens those opts with the recorded query replacing any preset `--query=` (options untouched when nothing was recorded), keeping the source, height and sink, and warns with the plugin prefix when no picker has run.
- [Buffer lines picker](issues/16-buffer-lines-picker.md): `buffer_lines(opts)` lists the current buffer's lines as `line|text` through `get_lines` with a per-call `bufnr`, ships no default fzf flags (the caller passes `--print-query` for the query behaviour), and moves the cursor to the picked line — at the query's first fuzzy match on the buffer line (character position converted to a byte column) when there is a match, at column 0 otherwise, and leaves the cursor alone when only the query is printed.
- [Quickfix stack picker](issues/15-quickfix-stack-picker.md): `quickfix_stack(opts)` lists the stack as `number|title|size|first-item` via the bundled `get_qf_stack` script (empty lists get an empty first item); a pick runs `:chistory <nr>` and opens the quickfix window; no picker-owned fzf flags.
- [Quickfix list picker](issues/14-quickfix-list-picker.md): `quickfix_list(opts)` closes the quickfix window and lists the current quickfix entries as `path|line|column|text` through the bundled `get_qf_list` script — entries outside the working directory keep their absolute path, unfiled ones are skipped, and a missing line or column falls back to 1; the picker ships no default fzf flags — the caller composes `--multi`, the `bat` preview and binds; one pick jumps to the file and column, several fill the quickfix list.
- [Command history picker](issues/13-command-history-picker.md): `command_history(opts)` lists the 15 most recent command-line history entries newest first via the bundled `get_command_history` script (RPC to the parent history); a pick re-runs it via feedkeys; no default fzf flags — the caller passes preview and action options.
- [Registers picker](issues/12-registers-picker.md): `registers(opts)` lists the numbered registers via `get_registers` as `number|value`; a pick sets the unnamed and `+` registers; no default fzf flags — the caller passes preview and action options.
- [Buffers picker](issues/11-buffers-picker.md): `buffers(opts)` lists listed, loaded buffers inside the working directory via `get_buffers` as `bufnr|relative-path`; one pick edits the file, several fill the quickfix list; no default fzf flags — `delete_buffer` (default `bufnr = "{1}"`) and `get_buffers` are referenceable via `script()`.
- [Global marks picker](issues/10-global-marks-picker.md): `global_marks(opts)` lists uppercase global marks inside the working directory via `global_marks` as `name|line|relative-path`; one pick jumps, several fill the quickfix list; no default fzf flags — the caller passes preview, multi-select and action binds through `options`.
- [Script bridge and entry parsing](issues/09-script-bridge-and-entry-parsing.md): bundled scripts live under `lua/fzf/scripts/` with a sibling `lib.lua` (socket connect, JSON config, sanitize/write_entry); `open` takes `{ script, config }` script sources and a `delimiter` (default `|`) threaded into the fzf flag and script JSON; `script(path, config)` returns the plain `nvim -l <path> <servername> '<json>'` command and also resolves bundled script names; `parse_entry(entry, delimiter)` splits fields by index.
- [Perf fix for the headless script spawn](issues/07-script-spawn-perf-fix.md): flag cleanup only — spawn scripts as plain `nvim -l <script> <servername> '<json>'`, no `--clean`/`-u NONE`/`-i NONE`/`--headless`; no worker, no extra inlining.
- [Baseline benchmark of the current picker implementation](issues/02-baseline-benchmark.md): every picker's open-to-first-paint is ~20 ms median (±1 ms) — script-backed, inline and shell sources alike — so the cost is fixed overhead (fzf start + terminal paint), not source spawn; floor ~5 ms. Harness at `~/.config/nvim/scripts/benchmark_pickers.lua`.
- **Async core**: no blocking `vim.fn` I/O — binary checks go through `vim.uv.fs_access`, the sink output file is read/unlinked with `vim.uv` + `vim.async.await`, health versions run `vim.system`; `open()` returns before the window opens (tests poll) and async continuations `vim.async.sleep(0)` back to the main loop before window, notify or sink work.
- **Spec and build tickets published**: `docs/fzf/spec.md` holds the plan; implementation tickets 08-31 in `issues/` are tracer bullets — core + test harness (08), script bridge (09), one ticket per ported picker (10-18), replay (19), `ui_select` (20), one ticket per follow-up picker (21-30), cut-over last (31). The perf ticket is still to come, from ticket 02.
- **`:checkhealth fzf`**: the spec includes `lua/fzf/health.lua` reporting the dependency binaries (`fzf`, `rg`, `bat`) — present/absent and version — alongside the lazy start-time checks.
- **`bat` is the caller's dependency**: no picker ships fzf flags, so preview commands (including `bat` ones) are the caller's; the plugin never checks `bat` — only `:checkhealth fzf` reports it.
- **Docs and CI**: docs per picker (README section, vimdoc via `make docs`), all local — no CI workflow.
- **Config cutover**: one swipe at the end. The dotfiles keep `shell_plugins/fzf.lua` (and its `fzf_scripts/`) until every ported picker is in; the final implementation ticket deletes the module and rebinds the keymaps and `vim.ui.select` to `require("fzf").*`.
- **Module name**: `fzf` — `require("fzf")`; no `fzf-nvim` alias.
- **Actions are the user's** (decided, no ticket): the plugin ships no action model. It exports `script(path, config)` — the resolved `nvim -l <path> <servername> '<json>'` command string — which the user drops into their own `--bind=...` or source, choosing the keybinding and field refs themselves. `path` can be a user path or a bundled script name (`delete_mark`, `global_marks`, ...), bundled scripts carry their own default config (`delete_mark` uses field 1), and optional `config` merges into the JSON config; a plain shell string is just an entry in `options` (`--bind='shift-tab:down+deselect'`), not a `script()` input.
- **Follow-up pickers, no new infra** (decided, no tickets): the spec carries these past the ported set, one picker per implementation ticket, each buildable on the ported infra — Files (`git ls-files` + untracked, `bat` preview), Help tags, Keymaps, Colorschemes, Diagnostics (`vim.diagnostic.get`, `bat` preview), Jumplist, Changelist, Oldfiles, Search history, Messages.
- `vim.ui.select` ports as-is (no ticket): honours `opts.prompt` and `opts.format_item`, ignores `kind`, calls `on_choice(nil)` on abort — the spec documents that contract as the decision.
- [Failure modes and notifications](issues/06-failure-modes-and-notifications.md): lazy `executable` checks for `fzf`/`rg` (WARN, no window); Esc and empty selections silent; script failure ERROR with stderr excerpt; replay-with-nothing WARN; one `[fzf-nvim]: ` notify helper.
- [Flag composition and shell quoting](issues/04-flag-composition-and-quoting.md): flags are plain concatenation (picker flags, caller's last; no plugin defaults); one shell string to `jobstart`; the plugin escapes what it builds, caller `options` stay raw shell.
- [Entry format contract between source and sink](issues/03-entry-format-contract.md): `|` stays the delimiter (default), content sanitized at the source (delimiter and newlines, `¬` internal), one shared `parse` helper by field index; `delimiter` is a per-call opt; scripts get servername as `arg[1]` and per-call config as a JSON blob in the last arg.
- [Public surface: functions, commands, config schema](issues/05-public-surface.md): plain functions per picker plus `open(opts)`, `replay()`, `ui_select`; no `setup()`, no `vim.g` config, no `:Fzf` command, no `<Plug>` maps (pickers take opts, so users bind functions directly); each picker takes an opts table merged over its own defaults; `plugin/fzf.lua` stays empty.
- [Headless script shipping and RPC patterns in plugins](issues/01-headless-scripts-and-rpc-patterns.md): parent resolves its scripts with `nvim_get_runtime_file()` and passes the path; child dials home over the socket (`$NVIM`/servername survives `jobstart { term = true }`); a fresh `nvim -l` child is ~5 ms, `-u NONE`/`-i NONE`/`--headless` are redundant under `-l` while `--clean` costs ~4 ms; amortise by inlining in-process sources, then a parent-driven persistent worker.

## Not yet specified

- Pickers that would need a new source kind or sink: LSP symbols/references, git commits/branches/stash, windows, commands. Not ruled out, just not specifiable on the ported infra.

## Out of scope

- Implementing the port. Wayfinder plans; the build runs after handoff via `/to-spec` + `/to-tickets`.
- Publishing/releasing v1 (GitHub releases, packaging, announcement).
- Porting the `gl i` / `gl u` git-hunk quickfix builders and the `wf_modules` helpers — they stay in the user's config.
