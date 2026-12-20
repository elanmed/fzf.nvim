# `fzf.nvim`

A Neovim plugin that runs `fzf` in a floating terminal window over a source of entries and hands the chosen entries to a sink.

## Features

- TODO

## Example config

```lua
require("fzf").open {
  source = { "one", "two" },
  height = 0.5,
  sink = function(entry)
    vim.notify(entry)
  end,
}
```

## Plug remaps

This plugin defines no `<Plug>` mappings yet.

## API

```lua
--- @class FzfOpenOpts
--- @field source? string|string[]
--- @field options? string[]
--- @field height? number fraction of the editor height, 0 to 1
--- @field sink? fun(entry: string)
--- @field sinklist? fun(entries: string[])

--- @param opts FzfOpenOpts
M.open = function(opts)
```

## Autocommand events

- `FzfOpen`: emitted after the picker window opens, with `data = { winnr, bufnr }`, so the user can restyle the window (border, title, etc.).
