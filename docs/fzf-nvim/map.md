# fzf.nvim: map

## Destination

A spec at `docs/fzf-nvim/spec.md` for turning the user's `lua/feature_complete/shell_plugins/fzf.lua` (819 lines, in the dotfiles at `/root/.dotfiles/neovim/.config/nvim/`) from a config module into the `fzf.nvim` plugin: what is copied, what is reworked, and why — ready for `/to-tickets`.

## Notes

**Source**: `/root/.dotfiles/neovim/.config/nvim/lua/feature_complete/shell_plugins/fzf.lua` plus `fzf_scripts/` (8 `nvim -l` scripts, `rg.sh`, `git_preview.sh`). The port target is this repo's template scaffold (`lua/fzf/init.lua`).

**Core infra stays**: a floating terminal window running `fzf` via `jobstart { term = true }`, and headless `nvim -l` scripts that talk back to the parent over a socket (`sockconnect` / `rpcrequest`). Everything else is open to review.

**Constraints settled while charting** — decided, don't re-litigate:

- No default keymaps. The plugin exposes functions, `<Plug>` maps, and user commands; the user binds them. Options come from `vim.g["fzf-nvim"]`.
- Scope is pickers + the `vim.ui.select` override. The `gl i` / `gl u` git-hunk quickfix builders and the `wf_modules` helpers stay in the user's config.
- Zero Lua deps: the handful of config helpers it needs get inlined on native APIs (`vim.tbl_map`, `vim.async.wrap`, `vim.async.run`). Only the `fzf` (and `rg`) binaries, checked lazily at picker start.
- Single-file plugin: all Lua lives in `lua/fzf/init.lua`; the headless scripts ship as runtime files.
- Tests stub at the boundaries, plus a fake `fzf` executable on the test `PATH` for whole-pipeline coverage.
- Perf is measure-first; the headless `nvim` spawn is the suspected cost.

**Skills every session should consult**: `writing-neovim-lua`, `writing-async-neovim-lua`, `testing-neovim-plugins`.

## Decisions so far

## Not yet specified

- New pickers beyond the ported set: which ones, which land first, and whether any change the picker model. (Fog: the set of names is not settled.)
- Whether `vim.ui.select` semantics beyond today's behavior (item formatting, `kind`, cancellation) need their own contract — depends on the public-surface decision.
- Where the spec itself splits into tickets, and how the port is sequenced — follows from the decisions, not visible yet.

## Out of scope

- Implementing the port. Wayfinder plans; the build runs after handoff via `/to-spec` + `/to-tickets`.
- Publishing/releasing v1 (GitHub releases, packaging, announcement).
- Porting the `gl i` / `gl u` git-hunk quickfix builders and the `wf_modules` helpers — they stay in the user's config.
