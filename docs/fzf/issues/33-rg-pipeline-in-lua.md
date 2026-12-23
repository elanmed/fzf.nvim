# 33: Ripgrep picker over a Lua-built pipeline

**What to build:** `rg(opts)` drops the bundled headless script: Lua builds the whole ripgrep pipeline as one shell command string, so a match list costs one `rg` instead of an `nvim -l` spawn (~150x faster). `include`/`exclude` stay as `rg` filter pipes, and an `awk` stage encodes entries the way `lib.entry` did. Both `get_rg_results.lua` and `get_rg_results.sh` are deleted; `field_layouts.get_rg_results` and the sink's `entry_reader` stay.

**Status:** ready-for-agent

## The command

Built in `M.rg` as a single string, used both as the picker's `source` and inside the `change:reload` and `ctrl-r` binds:

```
rg --null --field-match-separator=<delim> --column --color=never <flags> <query> | <awk> | rg --regexp <include> | rg --invert-match <exclude>
```

- `<delim>`: `opts.delimiter`, defaulting to `|`, `shellescape`d — still threaded to `--delimiter=` and the sinks.
- `<flags>`: `opts.flags` each `shellescape`d and joined by spaces, placed before the query. Nothing else is passed: `--hidden`, `--ignore-case` and `-g '!.git/**/*'` are removed, flags belong to the caller.
- `<query>`: `shellescape(opts.query)` (defaulting to `-- ''`) in the source, the raw `{q}` in the reload — the shell does the splitting, so flags typed into the query keep working.
- `<include>` / `<exclude>`: as they are today — alternatives joined with `|` and `shellescape`d — but placed after the awk stage so they match the encoded entry rather than the raw line.
- `|| true` stays on the reload bind, so a half-typed pattern never surfaces an error.

## The encoder

`rg --null` puts the path before a NUL, so the awk splits on it and re-joins with the delimiter, replacing the delimiter inside the path and text with `¬`, the same substitution `lib.encode_field` makes. Run with `-v d=<delim>`:

```awk
function enc(s,   n, a, i, out) {
  n = split(s, a, d); out = a[1]
  for (i = 2; i <= n; i++) out = out "¬" a[i]
  return out
}
BEGIN { FS = "\0" }
{
  n = split($2, f, d)
  text = f[3]; for (i = 4; i <= n; i++) text = text d f[i]
  print enc($1) d f[1] d f[2] d enc(text)
}
```

`lnum` and `col` are digits, so only the path and text need encoding.

## Acceptance criteria

- [ ] `rg()` resolves no bundled script: the source and the reload and swap binds are the Lua-built command, and `bundled_script`/`resolve_script` lose the `ext` parameter
- [ ] ripgrep runs with `--null --field-match-separator=<delimiter> --column --color=never` plus `opts.flags` and the query, and nothing else
- [ ] `opts.delimiter` reaches both ripgrep and the awk encoder, and the sinks still read entries with it
- [ ] entries come out `path|lnum|col|text` with the delimiter escaped to `¬` (`we|ird.txt` → `we¬ird.txt`)
- [ ] `opts.include` and `opts.exclude` filter after the encoder as `rg --regexp` / `rg --invert-match` pipes
- [ ] results are not sorted
- [ ] `get_rg_results.lua` and `get_rg_results.sh` are deleted, and `get_rg_results` is dropped from the README script list
- [ ] the `rg()` tests stop shelling out to the `.lua` script, drop the JSON-config assertions, and compare entries order-independently
- [ ] `docs/fzf/issues/18-rg-picker.md` and the `map.md` decision record the shell pipeline instead of `rg --json` in `vim.system` with `vim.regex` include/exclude
- [ ] `make deploy` passes

## Comments

- Sorting is dropped on purpose: ripgrep's parallel walk order stands, so the tests must not assert an order.
- Error handling is unchanged: the reload's `|| true` swallows a half-typed pattern and rg's stderr is not redirected.
- Multi-word queries still truncate, because `{q}` reaches the shell unquoted; that predates this ticket and is out of scope.
