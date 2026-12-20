# 06: Failure modes and notifications

Type: grilling
Status: resolved
Blocked by: None (can start immediately)

## Question

What does a picker do when: the `fzf` binary is missing; `rg` is missing; a headless script errors or returns no entries (`No git hunks found` today); the user aborts with Esc; replay is invoked with no previous picker?

Decide which cases notify (and at what level, through the plugin's prefixed notify helper), which return quietly, and what the message text conventions are.

## Answer

- **Missing binaries**: `vim.fn.executable` checked lazily at picker start (`fzf` for every picker, `rg` at `rg()`), never at load. Missing → WARN, return without opening a window.
- **Abort (Esc) and empty selections**: silent. Closing with nothing selected and a source with no entries both do nothing and say nothing.
- **Script failure**: ERROR when the script fails to start or exits non-zero, with a one-line stderr excerpt; reported only when the output is unusable, not on fzf's own exit status.
- **`replay()` with nothing to replay**: WARN `[fzf-nvim]: no previous picker`.
- **Conventions**: one prefixed notify helper, `[fzf-nvim]: <msg>`, `string.format` args; the prefix lives in exactly one place.
