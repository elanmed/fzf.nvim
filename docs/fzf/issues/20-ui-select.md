# 20: vim.ui.select override

**What to build:** `ui_select(items, opts, on_choice)` gives any plugin's select prompt fzf: the formatted items are listed, the prompt becomes the header, and the choice is returned by index; abort returns nothing.

**Blocked by:** 08 (Picker core and test harness)

**Status:** resolved

- [x] `ui_select` lists items formatted with `opts.format_item` (defaulting to the item), with `opts.prompt` as the header
- [x] the choice resolves to the selected item and its index; abort calls the callback with nil
- [x] `kind` is ignored
- [x] the function is exported, has its README section and regenerated vimdoc
- [x] tests assert the listed items, the header and both choice and abort paths
- [x] `make test`, `make lint`, `make format` pass
