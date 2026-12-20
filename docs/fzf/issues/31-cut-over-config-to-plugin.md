# 31: Cut the config over to the plugin

**What to build:** The user's Neovim config stops using its own fzf module and calls the plugin instead: every keymap is rebound, `vim.ui.select` is assigned to the plugin's, and the old module and its scripts are deleted.

**Blocked by:** 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20 (all ported pickers)

**Status:** ready-for-agent

- [ ] every picker keymap in the config calls the plugin's function, with its flags passed in the opts table
- [ ] `vim.ui.select` is assigned to the plugin's `ui_select`
- [ ] the old fzf module and its scripts directory are deleted from the config
- [ ] no behavior regresses: each picker works as before, driven by the plugin
