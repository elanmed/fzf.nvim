# fzf.nvim

The vocabulary of the fzf picker plugin: a floating terminal window running `fzf` over a source of entries, whose choice is handed to a sink.

## Language

**Picker**:
One opening of the fzf interface: a floating terminal window running `fzf` over a **source**, whose chosen **entries** go to a **sink**.
_Avoid_: menu, overlay, prompt

**Entry**:
One line the **source** emits and `fzf` displays — a delimited record whose field order is the picker's own.
_Avoid_: item, row, line

**Source**:
What feeds `fzf` its **entries**: a **script**, a shell command, or an in-process list.
_Avoid_: feed, input, data

**Sink**:
The function that consumes the chosen **entries** — `sink` for one, `sinklist` for several — and makes the picker's effect happen.
_Avoid_: callback, handler, action

**Replay**:
Reopening the last **picker** with its previous query restored, without rebuilding its source.
_Avoid_: resume, repeat

**Script**:
A standalone Lua file run by `nvim --headless -l` that pulls Neovim state back from the parent over RPC, and writes **entries** to stdout.
_Avoid_: helper, sidecar, worker
