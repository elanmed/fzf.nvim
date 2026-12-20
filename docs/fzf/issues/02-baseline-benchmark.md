# 02: Baseline benchmark of the current picker implementation

Type: task
Status: resolved
Blocked by: None (can start immediately)

## Question

Nothing to decide, but the perf decision can't be judged without a number: build a benchmark harness (the config already has `benchmark.sh`) recording open-to-first-paint per picker for the current `lua/feature_complete/shell_plugins/fzf.lua`, and record the numbers in this ticket's answer.

Run it in the user's Neovim config, since the plugin is not ported yet. The answer records the per-picker numbers, the machine, and how to re-run it.

## Answer

Harness: `~/.config/nvim/scripts/benchmark_pickers.lua` (in the Neovim config,
which is otherwise untouched).

Re-run, from the config dir (`~/.dotfiles/neovim/.config/nvim`):

```
nvim --headless -i NONE -u feature_complete.lua -l scripts/benchmark_pickers.lua [runs] [warmups]
```

Defaults are 10 runs / 3 warmups; the numbers below are `20 3`. The whole run
takes ~5 s.

What it measures: ms from invoking the picker's normal-mode keymap callback
(`<leader>l`, `<leader>b`, `<leader>zu`, `<leader>z;`, `<leader>i`,
`<leader>zf`, `<leader>zs`, `/`, `<leader>a`) to the first non-empty line in the
picker's terminal buffer (polled with `nvim_buf_get_lines` every 1 ms), then
kills the fzf job and closes the float. The harness builds a throwaway git repo
(30 files x 120 lines, 10 modified, 4 staged, 3 untracked), sets 3 global marks,
registers, 15 cmd-history entries and 3 quickfix lists, and `cd`s there, so
every picker has source data.

Machine: Linux 6.12.122+deb13-amd64 x86_64 (container), 11th Gen Intel i5-1135G7,
8 cpus. Neovim `v0.14.0-dev-76+g0c941b0332`, fzf 0.76.0, rg 15.2.0. Headless UI
size 80x24 (nvim default), 1 ms poll interval.

| picker          | min ms | median ms |
|-----------------|--------|-----------|
| marks           | 19.7   | 20.3      |
| buffers         | 19.4   | 20.5      |
| registers       | 19.5   | 20.5      |
| command history | 19.8   | 20.5      |
| git status      | 5.3    | 20.5      |
| quickfix list   | 19.7   | 20.6      |
| quickfix stack  | 19.7   | 20.5      |
| lines in buffer | 19.6   | 20.5      |
| rg              | 20.0   | 20.6      |

Reading: every picker's first paint lands at ~20 ms (±1 ms), so nothing in the
current implementation separates them; the pickers that spawn a full
`nvim -l fzf_scripts/*.lua` child per open (marks, buffers, registers, quickfix
list, quickfix stack, lines, git status) cost the same as the ones whose source
is inline (`echo` for command history) or a plain shell command (`rg`, `git
status --short`). The ~20 ms is fixed overhead (fzf startup plus the terminal
buffer reaching nvim), not source cost. Occasional runs paint in 5-6 ms (see the
git status min, and the same tail shows up for command history), so the
underlying floor is ~5 ms and the ~20 ms mode is the common case; means/maxes
from the run are in the harness output.
