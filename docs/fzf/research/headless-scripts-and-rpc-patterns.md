# Research: headless script shipping and RPC patterns

Resolved for [issue 01](../issues/01-headless-scripts-and-rpc-patterns.md).

Three kinds of evidence are used below, each marked inline:

- **doc** — the Neovim manual shipped with the binary: `$VIMRUNTIME/doc/<file>:<line>`,
  for NVIM v0.14.0-dev-76+g0c941b0332 (this container's `nvim`).
- **source** — plugin code from GitHub at a pinned commit (SHA in the Source list).
- **measured** — timings taken in this container (Linux, tmpfs-backed, warm cache;
  relative sizes are what matter, absolute values are best-case-ish).

## Verdict

1. `nvim -l` is the right vehicle, and the current invocation is over-specified:
   `-l` already skips user config, plugins, shada and swapfile (doc), so
   `-i NONE --clean -u NONE --headless` mostly re-states it — and `--clean` is the one
   flag that *costs* time (it re-enables builtin plugin loading) and removes the user
   dirs from `'runtimepath'`.
2. Ship one helper script per source; locate it from the **parent** (which has the
   plugin on `'runtimepath'`) via `nvim_get_runtime_file()`, and pass the absolute path
   to `nvim -l`. Do not ask the child to find plugin files: with `--clean` the child's
   `'runtimepath'` has no user dirs at all (measured), and with `-l` alone it has them
   but nothing requires them.
3. Passing the parent's `vim.v.servername` explicitly is the reliable channel;
   `$NVIM` is a documented and working fallback (doc + measured). `sockconnect` +
   `rpcrequest` is what fzf-lua does too (**source**).
4. Fresh-spawn cost is the whole cost (measured: ~5 ms per `nvim -l` child vs
   ~0.03 ms per request against a warm `--embed` worker), so amortisation matters only
   if per-picker spawn shows up in the baseline; the cheaper first wins are dropping
   `--clean` (~4 ms of the ~8 ms) and skipping the child entirely for trivial sources
   (fzf-lua's `multiprocess` bail-out, **source**).
5. Hard constraint either way: a child that calls back into the parent only works while
   the parent's event loop is free. Blocking the parent on the child (`:wait()`) while
   the child calls the parent deadlocks (measured).

## 1. What `nvim -l` is, and what the current flags add

`$VIMRUNTIME/doc/starting.txt:229-259` — `-l {script} [args]`:

- "Executes Lua {script} non-interactively (no UI) with optional [args] after processing
  any preceding Nvim |cli-arguments|, then exits. Exits 1 on Lua error."
- "All [args] are treated as {script} arguments and stored in the Lua `_G.arg` global
  table ... The {script} name is stored at `_G.arg[0]`."
- "Sets 'verbose' to 1 (like \"-V1\"), so Lua `print()` writes to output".
- "Skips user |config| unless |-u| was given. Disables plugins unless 'loadplugins' was
  set. Disables |shada| unless |-i| was given. Disables swapfile (like |-n|)."

So `-u NONE`, `-i NONE` and (for startup cost) `--headless` are redundant with `-l`:
`-l` is already "no UI" (doc, same paragraph), and `--headless` only adds "do not wait
for `nvim_ui_attach`" plus "stdio works as an arbitrary communication channel"
(`starting.txt:419-435`).

`--clean` is *not* a no-op on top of `-l` — `starting.txt:93-98`:

- "Excludes user directories from 'runtimepath'" (measured below: `~/.config/nvim`,
  `~/.local/share/nvim/site` disappear from `'runtimepath'`), and
- "Loads builtin plugins, unlike \"-u NONE -i NONE\"" — i.e. it turns `'loadplugins'`
  back on (measured: `loadplugins=true` under `--clean -l`, `false` under plain `-l`).

Measured (30 runs each, ms per invocation, whole process):

- `nvim -l script.lua` — 4–5 ms
- `nvim --headless -l script.lua` — 5–6 ms
- `nvim --clean --headless -l script.lua` — 9 ms
- `nvim -i NONE --clean -u NONE --headless -l script.lua` — 8–9 ms (the current config's flags)
- `nvim -es +'lua ...' +q` — 7 ms, `sh -c true` — 1 ms (shell hop the pipeline already pays)

`--startuptime` on the current flags attributes ~1.8 ms in `sourcing .../plugin/*.vim|*.lua`
and ~1.6 ms to `loading rtp plugins` between 5.2 ms and 8.9 ms — that is the
`--clean`-enabled builtin plugin load ("loading rtp plugins", starting.txt:109-113).

`--embed` is the alternative contract: "Use stdin/stdout as a msgpack-RPC channel ...
Nvim exits if the channel is closed" (`starting.txt:384-395`).

## 2. Locating the plugin's own scripts, and the child's `'runtimepath'`

The parent (a normal interactive session) resolves the helper with the documented
runtime-file API — `api.txt:1129-1148`, `nvim_get_runtime_file({name}, {all})`:
"Finds files in runtime directories, in 'runtimepath' order ... Always use forward
slashes ... An empty array is returned [when not found]". Then it passes the absolute
path to the child. Measured, in this container:

- `nvim --cmd 'set rtp+=/tmp/fakeplug' -l resolve.lua` →
  `nvim_get_runtime_file('scripts/get_buffers.lua', false)` returns
  `{ "/tmp/fakeplug/scripts/get_buffers.lua" }`; same for a wildcard with `all=true`.
- the same call under `--clean -u NONE --headless -l` returns `{}` and `'runtimepath'`
  contains no `~/.config/nvim` or `~/.local/share/nvim/site`; under plain `-l` those
  dirs are present but the plugin is not necessarily installed there.

Therefore: never resolve a plugin-relative script inside the child by runtimepath; the
child gets the absolute path as `arg[1]` (the current config's `get_fzf_script()` does
exactly this with `stdpath("config") .. "/fzf_scripts/<name>.lua"`).

If the *child* ever needs to find files next to itself (shared modules, sibling
scripts), the documented route is `lua.txt:238-241`, `*lua-script-location*`:
`debug.getinfo(1, 'S').source:gsub('^@', '')`; measured, `debug.getinfo(1, 'S').source`
is `@/tmp/bench/resolve.lua` and `arg[0]` is the same path, so
`vim.fs.dirname(arg[0])` works in a `-l` script. `require()` also searches
`'runtimepath'`-derived `package.path` entries, but Nvim does not track direct edits to
`package.path` (`lua.txt:228-235`), and `-l` gives you no plugin dirs under `--clean`
(measured) — so pass paths, do not `require` across the process boundary.

## 3. Talking back to the parent

Every Nvim starts an RPC server at startup: `v:servername` is "the first item returned
by |serverlist()|. Usually this is the named pipe created by Nvim at startup"
(`vvars.txt:530-537`); `--listen {addr}` overrides it (`starting.txt:437-444`).
Measured: a `nvim -l script.lua` child has a non-empty `v:servername` too, and
`--listen ''` does **not** disable it (still `/tmp/nvim.root/.../nvim.<pid>.0`) — a
headless helper leaks a second socket unless it stops it (see §4, fzf-lua does).

The parent can just hand over `vim.v.servername` as an argument (the config today) or
let the child read `$NVIM`; both are documented: "|$NVIM| is set to |v:servername| by
|terminal| and |jobstart()|" (`vvars.txt:539-555`, with a worked example that does
`pcall(vim.fn.sockconnect, 'pipe', vim.env.NVIM, {rpc=true})` then `vim.rpcrequest(...)`),
and the job environment table sets `$NVIM is set to |v:servername| of the parent Nvim`
(`vimfn.txt:5917`). Measured: `nvim --clean -l nvimsink.lua` spawned from a
`jobstart({'sh','-c', 'nvim ... | cat'}, {term=true})` — the flags the plugin uses — saw
`$NVIM` equal to the parent's `v:servername`. Passing the argument explicitly is still
preferable (fzf-lua prefers its own server variable, see §4).

Connection and call, both documented:

- `sockconnect({mode}, {address} [, {opts}])` returns a channel id ("0 on invalid
  arguments or connection failure"), `{opts}` includes `rpc: Use |msgpack-rpc| to
  communicate over the socket` (`vimfn.txt:10694-10733`).
- `vim.rpcrequest({channel}, {opts}, {method}, {...})` "Invokes |RPC| `method` on
  `channel` and blocks until a response is received", with an optional `timeout`
  (`lua.txt:705-720`).
- Security: "rpc channels are implicitly trusted and the process at the other end can
  invoke any |API| function!" (`channel.txt:145-150`); `trust` defaults to `true`
  (`api.txt:637-642`, set via `nvim_chan_set`). That is why passing the socket path as
  an argument/env var is safe to do locally and why no extra handshake is needed.

Cost measured (the child dialling the parent, then calling `nvim_exec_lua`):

- `sockconnect`: 0.03 ms; first request after connect: 0.012–0.014 ms;
  400 sequential `rpcrequest`s in one child: 5.74 ms total (0.0144 ms each).

So RPC round trips are cheap but not free: a source that issues one request per buffer
(4 per buffer in the current `get_buffers.lua`) spends ~5.6 ms of RPC per 100 buffers —
the same order as a fresh process spawn. One `nvim_exec_lua` that returns the whole list
is cheaper than a loop.

## 4. What existing fzf-frontend plugins do

All quotes are verbatim from the pinned sources; the survey behind this section is
reproducible from those commits.

### fzf.vim (junegunn/fzf.vim + junegunn/fzf)

- Renders in a **terminal buffer** inside a split/popup via the core plugin:
  `call termopen(command, fzf)` (`junegunn/fzf:plugin/fzf.vim:1123-1125`) after
  `nvim_create_buf(v:false, v:true)` + `nvim_open_win(...)`
  (`plugin/fzf.vim:1207-1212`), or a tmux popup with `--tmux`
  (`plugin/fzf.vim:705-730`). fzf.vim itself only calls `fzf#run` and throws without
  the core plugin (`autoload/fzf/vim.vim:127-132, 426, 2504`).
- Locates its own helpers at script load, no runtime-file lookup:
  `let s:bin_dir = expand('<sfile>:p:h:h:h').'/bin/'` and a `s:bin` dict of
  `bin/preview.sh`, `bin/tags.pl` (`autoload/fzf/vim.vim:113-116`).
- **No headless nvim, no socket RPC.** Its IPC is a FIFO: `mkfifo` plus a long-lived
  `cat <fifo>` job (`autoload/fzf/vim/ipc.vim:34-63`, `:92-105`) that fzf writes into
  with `--bind key:execute-silent:{ printf '%s' {} | tr '\n' '\1'; echo; } > fifo`
  (`autoload/fzf/vim/vim.vim:998`). Previews are bash, not nvim (`bin/preview.sh`).
- Entries: a string source becomes `(cmd)|fzf`, a list source is written to a temp file
  and `cat`ed (`plugin/fzf.vim:591-605`); results go to a temp file via a shell
  redirect and are read back in `on_exit` with `readfile()` (`plugin/fzf.vim:576,639`,
  `:1162-1170`).
- Cost tactics: memoised `fzf#exec` version probe (`autoload/fzf/vim.vim:120-134`),
  restarted (not respawned) fifo reader (`ipc.vim:84-106`), MRU buffer timestamps kept
  by autocommands instead of sorting on demand (`plugin/fzf.vim:137-149`).

### fzf-lua (ibhagwan/fzf-lua) — the closest prior art, and it does spawn `nvim -l`

- UI: its own float over a terminal started with `jobstart(..., { pty = true })`
  (`lua/fzf-lua/fzf.lua:255-259`), `vim.fn.jobstart` via `utils.termopen`, which wraps
  `jobstart{term=true}` on 0.11+ (`lua/fzf-lua/utils.lua:1927-1943`), window created by
  `utils.nvim_open_win(self.fzf_bufnr, true, winopts)` (`lua/fzf-lua/win.lua:905-913`).
- Locates its scripts from `debug.getinfo(1,"S").source`: `vim.g.fzf_lua_directory`
  and `vim.g.fzf_lua_root` computed once at load (`lua/fzf-lua/init.lua:2-6, 26-27`),
  then `path.join { vim.g.fzf_lua_directory, "rpc.lua" }` (`lua/fzf-lua/shell.lua:174`)
  and `vim.fn.fnamemodify(__FILE__, ":h") .. "/spawn.lua"` (`shell.lua:562-563`),
  `... / "/win_spawn.lua"` (`fzf.lua:165-177`). **No `nvim_get_runtime_file`.**
- Three headless helpers, all `nvim -u NONE -l <script>`:
  - `rpc.lua <id>` for Lua callbacks/actions invoked from inside fzf
    (`shell.lua:169-179`),
  - `spawn.lua <serialized opts>` as item producer (`shell.lua:560-566`),
  - `win_spawn.lua <specfile>` as the Windows TUI mediator that replaces fzf in the
    terminal buffer (`fzf.lua:164-177`).
- Back-channel: the parent starts its own server once and stores it in a global —
  `pcall(vim.fn.serverstart, "fzf-lua." .. os.time())` -> `vim.g.fzf_lua_server`
  (`init.lua:37-45`) — and hands it to children as `FZF_LUA_SERVER` in the job env
  together with `NVIM_LISTEN_ADDRESS = ""` ("will cause issues if already in use
  (#2253)", `fzf.lua:202-210`). The helper dials back with
  `vim.fn.sockconnect("pipe", opts.fzf_lua_server, { rpc = true })` and a blocking
  `vim.rpcrequest(chan_id, "nvim_exec_lua", ..., { ctx })` (`rpc.lua:87-94`), address
  resolved as `vim.env.FZF_LUA_SERVER or ... or vim.env.NVIM` (`rpc.lua:135`).
  Bulk data returns over a private socket the helper binds (`uv.pipe_bind`,
  `rpc.lua:19-24`) and the parent connects to (`uv.pipe_connect`, `shell.lua:140-152`).
- Helpers stop their own auto-started server so the second socket does not leak:
  `pcall(vim.fn.serverstop, vim.v.servername)` (`spawn.lua:41-43`, `rpc.lua:8-10`).
- Entries go through `$FZF_DEFAULT_COMMAND` rather than a pipe — the comment explains
  why: "fzf kills the command when it exits. This is especially important with our
  shell helper as io.write fails to select when the pipe is broken (EPIPE) so the
  neovim headless instance never terminates which hangs fzf on exit"
  (`fzf.lua:42-56`). Results are a redirect `> outputtmpname` read in `on_exit`
  (`fzf.lua:96-99, 260-271`). fzf's own `--listen` API is not used anywhere.
- Cost tactics: **skips the helper entirely** when nothing needs Lua-side processing —
  `if opts.multiprocess ~= true and type(contents) == "string" and not opts.fn_transform
  and not opts.fn_preprocess and not opts.fn_postprocess then return contents`
  (`shell.lua:271-283`); LRU cache of callbacks keyed by id (`shell.lua:96-121`);
  functions shipped as bytecode strings rather than code (`shell.lua:184-200`);
  window/buffer reused across redraws (`win.lua:903-905`); preview byte-cache
  (`previewer/bcache.lua`).

### telescope.nvim

No fzf and no terminal: `buftype = "prompt"` prompt buffer plus a results buffer
(`lua/telescope/pickers.lua:546-559, 577`), sources are `plenary.job` children whose
stdout lines are pushed into Lua (`lua/telescope/finders.lua:1, 101-120`). No
`nvim -l`, no `sockconnect`, no `--listen`. Only its `data/` dir is located from its
own file via `plenary.debug_utils.sourced_filepath()` +
`vim.fn.fnamemodify(sourced_file, ":h:h:h")` (`lua/telescope/utils.lua:526-531`).

## 5. Startup cost: how big, and what amortises it

Measured in this container (ms, unless noted):

- fresh `nvim -l script.lua` child, end to end from the parent including process wait:
  4.7–5.2 ms per picker (plus the ~1 ms shell the pipeline already spawns)
- the same child on the project's current flags (`-i NONE --clean -u NONE --headless
  -l`): 8–9 ms, i.e. `--clean` buys ~4 ms of builtin plugin loading
- warm, long-lived `nvim --clean --headless --embed` worker driven by the parent with
  `jobstart(..., {rpc=true})` + `vim.rpcrequest`: 0.028 ms per request after the first
- RPC back into the parent: 0.012–0.030 ms per request (see §3)
- `nvim -es +'lua ...' +q`: 7 ms; `sh -c true`: 1 ms

Reading of the numbers:

- The unit of cost is **process startup**, not RPC. A warm worker is ~150–180x cheaper
  per picker; the first request to a fresh `--embed` child pays its ~5 ms startup, so a
  worker must be reused across pickers to pay off.
- Removing `--clean` from the spawn is the cheapest single win (~40 % of the spawn)
  and has no behavioural downside for a `-l` script, since `-l` already skips config,
  plugins, shada and swapfile (doc above).
- A persistent worker has to solve the direction of the calls. Two shapes:
  - **Parent-driven worker**: parent spawns one `nvim --clean --headless --embed`
    (or `jobstart({...}, {rpc = true})`, `vimfn.txt:5879-5985` opts `rpc`/`term`)
    and calls into it with `vim.rpcrequest`. The worker cannot call back into the
    parent while the parent is blocked in that request (§6), so the parent must send
    the data it needs (buffers, lines, registers, marks) as request arguments. This
    is the only shape that can serve a source *without* the parent being idle, and it
    replaces the child's `sockconnect` entirely.
  - **Child-driven worker** (what fzf-lua does): a long-lived helper that connects to
    the parent's socket and asks for what it needs. It requires the parent's event
    loop to stay free; it does not need to be a new nvim per picker either, but the
    socket plumbing and lifetime management are the plugin's own job.
- Inlining trivial sources removes the spawn without any worker: the parent already
  has the buffer list, line list, marks, registers and quickfix stack in-process. It
  can hand entries to fzf via a temp file, `jobstart` stdin, or `$FZF_DEFAULT_COMMAND`
  the way fzf-lua does (`fzf.lua:42-56`), and read the selection from the result file.
  That is the same trick as fzf-lua's `multiprocess` bail-out (`shell.lua:271-283`).
- There is a second socket cost worth noting if scripts stay: every child `nvim`
  starts an RPC server of its own (measured, §3) and only fzf-lua bothers to stop it
  (`serverstop(vim.v.servername)`, `spawn.lua:41-43`).

## 6. Hazards found (all measured)

- **Calling back into a blocked parent deadlocks.** With the parent in
  `vim.system({...}):wait()` (`lua.txt:5462-5474`, "Blocks until the process exits")
  a child doing `sockconnect` + `rpcrequest` to the parent hung until the 60 s timeout.
  The same child succeeds when the parent waits in `vim.wait()` instead
  (`lua.txt:2251-2258`, "Nvim processes other events while waiting"). The shippable
  pattern is the plugin's current one: the child runs behind a shell pipeline in a
  terminal window while the parent sits idle, so the parent's loop answers the
  child's requests. Any future "run the source synchronously and collect stdout"
  helper must not use `:wait()`.
- **`-l` sets 'verbose' to 1** (`starting.txt:239-241`), so message-producing Lua goes
  to the child's stdout. Measured with `nvim -l` on a script doing `print`,
  `:echo`, `nvim_echo`, `vim.notify` and `error`: stdout got only `print`; `:echo`,
  `nvim_echo`, `notify` and the error + traceback went to stderr. So stdout is clean
  as long as the script writes entries with `io.write`/`print` and no library `print`s
  debug output — a `print` from a loaded module would land in fzf's input.
- **A broken pipe hangs the child**: fzf-lua's comment says it outright — `io.write`
  fails on EPIPE when fzf exits early, "the neovim headless instance never terminates
  which hangs fzf on exit" (`fzf.lua:42-56`). fzf-lua's answer is `$FZF_DEFAULT_COMMAND`
  so fzf owns the producer's lifetime.
- `--clean` silently re-enables `'loadplugins'` and drops user dirs from
  `'runtimepath'` (§1); a helper that works on the developer's machine and not when
  invoked with `--clean` usually fails on that.

## 7. What this implies for fzf.nvim

- Keep one `nvim -l` script per source, shipped as runtime files; the parent resolves
  each with `nvim_get_runtime_file('<path>', false)` and passes the absolute path plus
  `vim.v.servername`.
- Spawn as `nvim -l <path> <servername> [args]`. Drop `--clean`, `-u NONE`, `-i NONE`
  and `--headless` (all redundant or costly for `-l`, §1); this alone should be worth
  ~4 ms per picker against today's flags.
- In each script: `assert(arg[1])`, `sockconnect('pipe', arg[1], { rpc = true })`,
  batch the state reads into as few `rpcrequest`s as possible (`nvim_exec_lua`),
  write entries with `io.write`, then `chanclose` — and `pcall(vim.fn.serverstop,
  vim.v.servername)` so the child does not leave a second socket behind.
- If a picker's source is already in the parent's memory, do not spawn at all: feed fzf
  from the parent (temp file / stdin / `$FZF_DEFAULT_COMMAND`) and read the selection
  from a result file, as both fzf.vim and fzf-lua do.
- Measure before building a worker: at ~5 ms per spawn, a persistent `--embed` worker
  only pays off if the script path is kept. If it is kept, the parent-driven shape
  (send state as request arguments, never call back from a child into a blocked
  parent) is the deadlock-free one, and the worker must be `--headless --embed` so it
  does not wait for a UI attach (`starting.txt:384-395`; measured working).

## Sources

Neovim 0.14.0-dev-76+g0c941b0332 manual, `$VIMRUNTIME/doc`:

- `starting.txt:93-98` (`--clean`, `--noplugin`), `:109-113` (`--startuptime`),
  `:128-139` (`-c`), `:197-219` (`-es`), `:229-259` (`-l`, `lua-args`, `lua-shebang`),
  `:384-395` (`--embed`), `:419-435` (`--headless`), `:437-444` (`--listen`)
- `vvars.txt:530-537` (`v:servername`), `:539-555` (`$NVIM` + parent-request example)
- `vimfn.txt:5879-5985` (`jobstart()`, `jobstart-env`, `term`/`rpc`/`pty`),
  `:10694-10733` (`sockconnect()`)
- `lua.txt:212-241` (`package.path` from `'runtimepath'`, `*lua-script-location*`),
  `:705-720` (`vim.rpcrequest()`), `:2251-2276` (`vim.wait()`), `:5462-5474`
  (`SystemObj:wait()`), `:5523+` (`vim.system()`)
- `channel.txt:145-150` (`channel-rpc`, implicit trust), `:20-29` (ways to open a channel)
- `api.txt:637-642, 905-906` (`trust` option of `nvim_chan_set()`),
  `:1129-1148` (`nvim_get_runtime_file()`)
- `lua-async.txt:8-25` (`vim.async`; `vim.async.run` measured working in `nvim -l`)

Plugin sources (GitHub raw, pinned):

- `junegunn/fzf.vim` @ `fe5f1fd45418c1a4d905f44a59357008058cc789`: `autoload/fzf/vim.vim`,
  `autoload/fzf/vim/ipc.vim`, `plugin/fzf.vim`, `bin/preview.sh`
- `junegunn/fzf` @ `9438a918fbdefe05b1ead1fcfe598d906c3011f1`: `plugin/fzf.vim`
  (the terminal-buffer / popup rendering that fzf.vim delegates to)
- `ibhagwan/fzf-lua` @ `eabc3960f3b6748f4d799ab7d5774538b5150f4c`: `lua/fzf-lua/init.lua`,
  `shell.lua`, `fzf.lua`, `win.lua`, `utils.lua`, `rpc.lua`, `spawn.lua`,
  `win_spawn.lua`, `profiles/fzf-tmux.lua`, `previewer/bcache.lua`
- `nvim-telescope/telescope.nvim` @ `1e1bab730218eaf97fce743be3f56e51075928ac`:
  `lua/telescope/pickers.lua`, `finders.lua`, `utils.lua`

Measured with the container's `nvim` (see §1, §3, §5, §6): flag/startup timings,
`'runtimepath'` contents under `-l` and `--clean`, `nvim_get_runtime_file`,
`$NVIM` propagation through a `jobstart(..., {term=true})` shell pipeline,
`sockconnect`/`rpcrequest` latency, the blocked-parent deadlock, `-l` stdout/stderr
splitting, and `vim.async` inside a `-l` script.
