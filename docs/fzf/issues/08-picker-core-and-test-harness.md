# 08: Picker core and test harness

**What to build:** Calling `open(opts)` opens a bottom-anchored floating window whose terminal runs `fzf` over a source, and hands the chosen entries to `sink` (one) or `sinklist` (many). The core also carries the plugin's notify helper, lazy binary checks, its health check, and the test harness the rest of the port is tested with.

**Blocked by:** None (can start immediately)

**Status:** resolved

- [x] `open` opens the window at the given height fraction, emits `FzfOpen` with the window and buffer, and resizes on `VimResized`
- [x] chosen entries reach `sink` (one line) or `sinklist` (all lines); an abort does nothing and says nothing
- [x] a missing `fzf` binary warns with the plugin prefix and opens no window
- [x] `:checkhealth fzf` reports `fzf`, `rg` and `bat` presence and versions
- [x] a fake `fzf` executable on the test `PATH` drives the source-to-sink pipeline; window config, the open user event, sink dispatch and the missing-binary warning are asserted in a child Neovim
- [x] `make test`, `make lint`, `make format` pass
