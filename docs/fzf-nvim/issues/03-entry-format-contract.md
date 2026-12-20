# 03: Entry format contract between source and sink

Type: grilling
Status: open
Blocked by: None (can start immediately)

## Question

Entries flow script/source → stdout → `fzf` → sink as `|`-delimited strings, split ad hoc in every sink (`vim.split(entry, "|")[2]`), with `--delimiter='|'` passed to fzf.

Do we keep the delimiter string as the contract — copied as-is, per-picker field order documented — or introduce an explicit entry contract (documented field order per picker, a shared parser, escaping for `|` inside file contents or register values)? Decide, and say what a picker author must follow.
