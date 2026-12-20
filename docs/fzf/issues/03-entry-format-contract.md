# 03: Entry format contract between source and sink

Type: grilling
Status: resolved
Blocked by: None (can start immediately)

## Question

Entries flow script/source → stdout → `fzf` → sink as `|`-delimited strings, split ad hoc in every sink (`vim.split(entry, "|")[2]`), with `--delimiter='|'` passed to fzf.

Do we keep the delimiter string as the contract — copied as-is, per-picker field order documented — or introduce an explicit entry contract (documented field order per picker, a shared parser, escaping for `|` inside file contents or register values)? Decide, and say what a picker author must follow.

## Answer

- **Delimiter stays a single character in the line**, default `|`; `fzf`'s `--delimiter=`, `{1}`/`{2}` binds and previews keep working.
- **Content is sanitized at the source**, not escaped: content fields replace the delimiter (and newlines, as `get_registers` already does with `¬`) before writing. The sanitize char is internal, not an option.
- **Parsing goes through one shared helper** in the single file, by field index; each picker's field order is documented in the spec.
- **`delimiter` is a per-call opts key** (default `"|"`), threaded into the script, the fzf flag, and the parser — no global.
- **Script arguments**: `arg[1]` stays the servername; all per-call config travels as a JSON blob in the last argument (`{ delimiter = "|" }`, plus e.g. `bufnr` for `get_lines`), so arity never reshuffles.
