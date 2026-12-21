# Repository instructions

See the Makefile for the available development, test, lint, format, documentation, and deploy targets. After making changes, run `make deploy` before considering the work complete.

## Coding conventions

- Native APIs only, zero Lua dependencies.
- Plain string helpers only (`vim.split`, `vim.trim`, `vim.fs`): no regexes, no Lua pattern matching.
- Async over blocking in plugin code: use `vim.async` with `vim.uv`/`vim.system` for filesystem, process and executable checks. Keep `vim.fn` for non-blocking helpers with no native equivalent (`tempname`, `shellescape`, `jobstart`). After an `await`, `vim.async.sleep(0)` back to the main loop before calling Neovim APIs or sinks. Mark functions that call `vim.async.await` with `--- @async`; helpers that spawn and return a task (`vim.async.run(...)`) stay plain. Test files may use `vim.fn` freely.
- Type all functions and fields with LuaLS annotations; `make lint` passes at Warning level.
- Write comments only when asked.

## Agent skills

### Issue tracker

Local markdown: one directory per feature under `docs/<feature-slug>/` holding `spec.md` and `issues/NN-<slug>.md`. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default roles, each string equal to its role name. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `docs/GLOSSARY.md` and `docs/adr/`. See `docs/agents/domain.md`.
