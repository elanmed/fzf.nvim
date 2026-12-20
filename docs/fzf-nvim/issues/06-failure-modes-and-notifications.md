# 06: Failure modes and notifications

Type: grilling
Status: open
Blocked by: None (can start immediately)

## Question

What does a picker do when: the `fzf` binary is missing; `rg` is missing; a headless script errors or returns no entries (`No git hunks found` today); the user aborts with Esc; replay is invoked with no previous picker?

Decide which cases notify (and at what level, through the plugin's prefixed notify helper), which return quietly, and what the message text conventions are.
