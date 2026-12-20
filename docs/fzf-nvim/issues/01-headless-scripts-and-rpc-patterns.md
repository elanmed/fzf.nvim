# 01: Headless script shipping and RPC patterns in plugins

Type: research
Status: resolved
Blocked by: None (can start immediately)

## Question

Two facts the spec needs from outside this repo:

1. How do Neovim plugins locate and invoke their own headless scripts — resolving script paths from the plugin's runtime files, `nvim -l` vs `-c`, passing the parent's `servername` — and what do existing fzf-frontend plugins do for a terminal-buffer-fzf-plus-helper-scripts architecture? Cite primary sources (Neovim docs, plugin source).
2. What is known about headless `nvim` startup cost and how it can be reduced or amortized: `--clean -u NONE` today, persistent worker over RPC, inlining trivial sources.

Deliverable: one cited markdown file in the repo, linked from this ticket's answer.

## Answer

Findings: [research/headless-scripts-and-rpc-patterns.md](../research/headless-scripts-and-rpc-patterns.md) — Neovim `$VIMRUNTIME/doc` (v0.14.0-dev-76), plugin source at pinned commits (`junegunn/fzf.vim`, `junegunn/fzf`, `ibhagwan/fzf-lua`, `nvim-telescope/telescope.nvim`), and timings measured in this container.

1. **Script location and invocation.** The parent resolves its own shipped scripts with `nvim_get_runtime_file()` (`api.txt:1129-1148`) and passes the absolute path to the child; the child must not look itself up by runtimepath, because `--clean` strips user dirs from `'runtimepath'` (measured) — a child that needs siblings uses `arg[0]` / `debug.getinfo(1,'S').source` (`*lua-script-location*`, `lua.txt:238-241`). Prior art splits: fzf-lua ships three `nvim -u NONE -l` helpers, resolving them from `debug.getinfo(1,"S").source` once at load (`init.lua:26-27`, `shell.lua:174`, `shell.lua:562-563`, `fzf.lua:174`), starts its own RPC server once (`serverstart`, `init.lua:37-45`) and passes it as `$FZF_LUA_SERVER`, children dial back with `sockconnect` + blocking `rpcrequest(nvim_exec_lua)` (`rpc.lua:87-94`) and stop their own server (`spawn.lua:41-43`); fzf.vim ships no headless nvim at all (FIFO + `cat` job, `ipc.vim:34-63`); telescope uses neither. Passing `vim.v.servername` explicitly is the reliable channel; `$NVIM` is documented (`vvars.txt:539-555`) and measured to arrive intact through the plugin's `jobstart(..., {term=true})` shell pipeline. RPC channels are implicitly trusted (`channel.txt:145-150`).
2. **Headless startup cost.** Measured: a fresh `nvim -l` child costs 4.7–5.2 ms end to end, the current `-i NONE --clean -u NONE --headless -l` flags 8–9 ms, a warm persistent `nvim --clean --headless --embed` worker 0.028 ms per `rpcrequest`, a child→parent `sockconnect`+request 0.012–0.030 ms (0.0144 ms each over 400 calls). So process startup is the whole cost: `-l` already skips config/plugins/shada/swapfile (`starting.txt:229-259`), which makes `-u NONE`, `-i NONE` and `--headless` redundant, while `--clean` actively costs ~4 ms by re-enabling builtin plugin loading and drops user `'runtimepath'` dirs. Amortisation options, cheapest first: drop those flags; skip the helper entirely for in-process sources (fzf-lua's `multiprocess` bail-out, `shell.lua:271-283`, and its `$FZF_DEFAULT_COMMAND` feed, `fzf.lua:42-56`); and only then a persistent worker. A child calling back into the parent works only while the parent's loop is free — the parent blocked in `SystemObj:wait()` while the child `rpcrequest`s it deadlocks (measured); `vim.wait()` serves events (`lua.txt:2251-2258`). A persistent worker should therefore be parent-driven (`rpcrequest` into `nvim --headless --embed`, state passed as request arguments), and batch state reads into one `nvim_exec_lua` to avoid per-buffer round trips. Also: `-l` sets `'verbose'=1` (`starting.txt:239-241`) so `print`/`io.write` go to stdout (messages and errors go to stderr, measured), and a child `nvim` starts its own RPC server that leaks unless stopped.
