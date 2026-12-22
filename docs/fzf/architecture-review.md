# fzf.nvim: architecture review

Architectural friction surfaced as deepening candidates, in the vocabulary of the
codebase-design skill (module, interface, implementation, depth, seam, adapter,
leverage, locality) and the domain glossary (`docs/GLOSSARY.md`): picker, entry,
source, sink, replay, script.

Scope: `lua/fzf/init.lua`, `lua/fzf/health.lua`, `lua/fzf/scripts/*`, reviewed
against the hot spot of the commit history — one picker per commit, all inside
`init.lua`.

**Constraint**: the plugin stays a single file — all plugin Lua lives in
`lua/fzf/init.lua`, the headless scripts ship as runtime files
(`docs/fzf/map.md`), and `health.lua` is the one exception. No candidate below
adds a Lua file: each deepening lands as an internal seam inside `init.lua`,
`scripts/lib.lua`, `health.lua` or the script bodies.

## 1. Give the entry format an owner — Strong

**Files**: `lua/fzf/scripts/lib.lua`, `lua/fzf/init.lua`,
`lua/fzf/scripts/get_command_history.lua`, `get_search_history.lua`

**Problem**: the entry format has no module. `sanitize` is implemented twice
(`lib.lua:37`, `init.lua:517`), `parse_entry` never reverses the `¬`
substitution, and field order is copied into `{2}` refs and sink index triples.

**Solution**: keep the codec in `scripts/lib.lua` (already the scripts' shared
module) and have `init.lua` load that same file for its own encode/decrease, so
one implementation of encode, decode, delimiter and named field lookup serves
both sides without a new file; raw writing stays an explicit escape hatch in
its interface.

**Wins**: locality: format bugs live in one module · leverage: one codec, two
adapters · field names replace index triples · tests cross the codec's
interface.

## 2. Let scripts be bodies, not boot sequences — Strong — done

**Files**: `lua/fzf/scripts/lib.lua`, `get_buffers.lua`, `get_qf_list.lua`,
`get_qf_stack.lua`, `get_rg_results.lua`, `delete_mark.lua`,
`restore_git_file.lua`

**Problem**: the script protocol (`arg[1]` servername, last-arg JSON, optional
`arg[2]` query, connect, close, serverstop) is copied into every script, and
early returns copy the cleanup (`get_buffers.lua:14-18`).

**Solution**: `lib.run(body)` in the existing `scripts/lib.lua` owns arg
parsing, connect and guaranteed shutdown; each script becomes a body plus its
config.

**Wins**: locality: protocol bugs fixed once · scripts shrink to their
behaviour · cleanup cannot be forgotten · one interface for new scripts.

## 3. Collapse the picker construction tower — Strong — done

**Files**: `lua/fzf/init.lua:463-511` (`bundled_picker`, `file_picker`), the 15
`make_sinks` closures

**Problem**: every picker builds a `make_sinks` closure whose only reason to
exist is to receive a delimiter the picker cannot resolve, and `file_picker` is
a shallow pass-through between that closure and `bundled_picker` (deletion test:
deleting it puts ~10 lines back in ~8 callers, no complexity concentrated).

**Solution**: inside `init.lua`, resolve the delimiter before building sinks and
express the jump/quickfix sink as data on the picker spec, removing the closure
tower.

**Wins**: delete 15 closures · `file_picker` collapses into the spec ·
leverage: one interface, N pickers · sinks become plain data to test.

## 4. One field layout, declared once — Worth exploring

**Files**: `get_keymaps.lua:27`, `get_git_status.lua:24`, `global_marks.lua:42`,
`init.lua:375-379`, `:707`, `:773`, `:861`, `tests/test_init.lua:580-597`

**Problem**: "field 2 is the path" is asserted independently by the script
writer, the parent sink index, the `{2}` placeholder in
`bundled_script_defaults` and a JSON snapshot in tests; renaming a field means
finding four places.

**Solution**: each picker declares its fields by name in its `init.lua` spec
once; sinks and script defaults refer to names rather than indices, and the
scripts emit through the shared codec from candidate 1.

**Wins**: locality: field order lives in one place · defaults stop knowing
placeholder syntax · tests assert names · leverage across the file-sink
pickers.

## 5. Stop owning defaults at both ends of the seam — Worth exploring

**Files**: `init.lua:3-4`, `:87`, `:391`, `get_command_history.lua:6`,
`get_search_history.lua:6`, `get_keymaps.lua:7`

**Problem**: the same default is stated by the parent and the script, delimiter
precedence differs between the two command builders, and `init.lua` names
script-private config keys.

**Solution**: scripts own their config defaults; `init.lua` sends only what the
caller supplied, through one command builder with a single precedence rule.

**Wins**: one owner per default · precedence settled at one seam · parent stops
naming private keys.

## 6. Make replay state a module with invariants — Worth exploring

**Files**: `init.lua:196-225`, `:254`, `:342-370`, `:625`, `:849`

**Problem**: replay snapshots `FzfOpenOpts` with `options` optional, then
assumes a list, and re-fires sink closures that captured open-time state like
`bufnr`; the "sink may await" rule is undocumented at the interface.

**Solution**: an internal replay-state seam in `init.lua` holding a normalized
record with the invariant that `options` is always a list, reopening through
the picker so sinks read current state; state the await rule on the sink
fields.

**Wins**: invariant lives in one place · replay stops firing stale closures ·
await rule stated at the seam.

## 7. One binary check, and a seam you can test — Speculative

**Files**: `init.lua:117-131`, `health.lua:6-20`, `init.lua:44`, `:60`, `:94`,
`:410`, `:659`, `tests/fixtures/bin/nvim`

**Problem**: the async executable check is copied verbatim into `health.lua`
because `init.lua` exports nothing, and the command/argv contract can only be
observed through a fake process.

**Solution**: `health.lua` takes the check from `require("fzf")` instead of
copying it (both files already exist), and a script-source value in `init.lua`
exposes command and argv as data testable at the seam.

**Wins**: one binary check, two callers · contract testable without processes ·
health stops copying init.

## Top recommendation

**Give the entry format an owner.** Strings are the contract between every
script and every sink, and nobody owns it: encode is duplicated, decode is
lossy, field order is copied across four places. Deepening that module — inside
the existing `scripts/lib.lua`, loaded by `init.lua` — gives the format locality
and lets the pickers above declare their fields by name.
