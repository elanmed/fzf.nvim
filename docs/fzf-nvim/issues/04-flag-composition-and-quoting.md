# 04: Flag composition and shell quoting

Type: grilling
Status: open
Blocked by: None (can start immediately)

## Question

Today flags are raw shell strings concatenated in order: `default_opts`, `multi_select_opts`, `qf_preview_opts`, then per-picker options, then the user's `options`, all joined with spaces and handed to `jobstart` as one command line; `source` is either a script command, a shell command, or an in-memory list turned into `echo <shellescape(table.concat(...))>`.

Decide how default flags, per-picker flags, and user-configured flags compose (override? append? replace per picker?), and whether the command is built as a raw string (as today) or escaped as an argument list. Name the failure this closes (a path or query with a space, quote, or `|`).
