# 08: Picker core and test harness

**What to build:** Calling `open(opts)` opens a bottom-anchored floating window whose terminal runs `fzf` over a source, and hands the chosen entries to `sink` (one) or `sinklist` (many). The core also carries the plugin's notify helper, lazy binary checks, its health check, and the test harness the rest of the port is tested with.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [ ] `open` opens the window at half or full height, sets the title, and resizes on `VimResized`
- [ ] chosen entries reach `sink` (one line) or `sinklist` (all lines); an abort does nothing and says nothing
- [ ] a missing `fzf` binary warns with the plugin prefix and opens no window
- [ ] `:checkhealth fzf` reports `fzf`, `rg` and `bat` presence and versions
- [ ] a fake `fzf` executable on the test `PATH` drives the source-to-sink pipeline; window config, title, sink dispatch and the missing-binary warning are asserted in a child Neovim
- [ ] `make test`, `make lint`, `make format` pass
