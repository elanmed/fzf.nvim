# 02: Baseline benchmark of the current picker implementation

Type: task
Status: claimed
Blocked by: None (can start immediately)

## Question

Nothing to decide, but the perf decision can't be judged without a number: build a benchmark harness (the config already has `benchmark.sh`) recording open-to-first-paint per picker for the current `lua/feature_complete/shell_plugins/fzf.lua`, and record the numbers in this ticket's answer.

Run it in the user's Neovim config, since the plugin is not ported yet. The answer records the per-picker numbers, the machine, and how to re-run it.
