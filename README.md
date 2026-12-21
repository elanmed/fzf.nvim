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
--- @class FzfScriptSource
--- @field script string shipped script name under lua/fzf/scripts
--- @field config? table<string, any> per-call JSON config passed to the script

--- @class FzfOpenOpts
--- @field source? string|string[]|FzfScriptSource
--- @field options? string[]
--- @field delimiter? string single-character entry delimiter, defaults to "|"
--- @field height? number fraction of the editor height, 0 to 1
--- @field sink? fun(entry: string)
--- @field sinklist? fun(entries: string[])

--- @param opts FzfOpenOpts
M.open = function(opts)

--- @param path string
--- @return string
M.script = function(path)

--- @param entry string
--- @param delimiter? string
--- @return string[]
M.parse_entry = function(entry, delimiter)
```

## Autocommand events

- `FzfOpen`: emitted after the picker window opens, with `data = { winnr, bufnr }`, so the user can restyle the window (border, title, etc.).
