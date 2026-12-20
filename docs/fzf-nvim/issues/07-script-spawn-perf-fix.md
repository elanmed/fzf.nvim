# 07: Perf fix for the headless script spawn

Type: grilling
Status: open
Blocked by: 01, 02

## Question

Given the baseline numbers (02) and the ecosystem patterns (01), which fix does v1 take for the per-picker and per-reload headless `nvim -l` spawn: keep the fresh spawn, inline the trivial pickers' sources in-process (command history already is), or amortize with a persistent worker nvim over RPC? State the target the fix has to hit and what is left for later.
