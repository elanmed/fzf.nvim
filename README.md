# `fzf.nvim`

Run `fzf` over entries in a floating terminal and send the picks to a sink.

## Scripts

Referenceable through `script(name)`:

- `delete_mark`
  - delete the mark in field 1.
- `global_marks`
  - list uppercase global marks in the working directory as `name|line|relative-path`.
- `delete_buffer`
  - delete the buffer in field 1.
- `get_buffers`
  - list listed, loaded buffers in the working directory as `bufnr|relative-path`.
- `get_registers`
  - list numbered registers as `number|value`.
- `get_command_history`
  - list recent command-line history entries, newest first.
- `get_lines`
  - list a buffer's lines as `line|text`.
- `get_qf_list`
  - list the current quickfix entries as `path|line|column|text`.
- `get_qf_stack`
  - list the quickfix stack as `number|title|size|first-item`.
- `get_git_status`
  - list git status entries as `status|path`, with renames reduced to the new path.
- `restore_git_file`
  - restore the tracked file in field 2, or remove it when untracked.
- `get_files`
  - list tracked files and untracked files git does not ignore, one path per entry.
- `get_help_tags`
  - list every help tag in the runtime as `tag|path`, with the path of the help file holding it.
- `get_keymaps`
  - list the mappings of the configured mode as `mode|lhs|description|rhs`, skipping Lua callback mappings.
- `get_colorschemes`
  - list the colorscheme names Neovim reports as available.
- `get_diagnostics`
  - list the current buffer's diagnostics as `path|line|column|severity|message`.
- `get_oldfiles`
  - list the recent files Neovim remembers, cwd-relative where possible.
- `get_search_history`
  - list recent search patterns, newest first.
- `get_local_marks`
  - list the current buffer's lowercase marks as `name|line`.
- `get_rg_results`
  - run ripgrep with the `query` from the config, or from the argument the picker puts before it, and list matches as `path|line|column|text`, filtered by the configured `include`/`exclude` regexes.

## Example

Bind a bundled script to a key in a picker:

```lua
local fzf = require "fzf"

fzf.global_marks {
  options = {
    "--preview='echo {3}'",
    "--bind='ctrl-d:execute(" .. fzf.script "delete_mark" .. ")'",
  },
}
```

`fzf.script "delete_mark"` resolves the bundled script to `nvim -l <path> <servername> '<json>'` with the script's own default config (`{ mark = "{1}" }`) filled in, so the bind deletes the mark in field 1.

## API

```lua
--- @class FzfScriptSource
--- @field script string bundled script name under lua/fzf/scripts
--- @field config? table<string, any> per-call JSON config passed to the script

--- @class FzfOpenOpts
--- @field source? string|string[]|FzfScriptSource
--- @field options? string[]
--- @field delimiter? string single-character entry delimiter, defaults to "|"
--- @field height? number fraction of the editor height, 0 to 1
--- @field sink? fun(entry: string)
--- @field sinklist? fun(entries: string[])
--- @field on_abort? fun() called when the picker closes with nothing chosen or cannot open
--- @field replayable? boolean skip replay() recording when false, defaults to true

--- @class FzfPickerOpts
--- @field options? string[]
--- @field delimiter? string single-character entry delimiter, defaults to "|"
--- @field height? number fraction of the editor height, 0 to 1

--- @param opts FzfOpenOpts
M.open = function(opts)

--- @param opts? FzfPickerOpts
M.global_marks = function(opts)

--- @param opts? FzfPickerOpts
M.buffers = function(opts)

--- @param opts? FzfPickerOpts
M.registers = function(opts)

--- @param opts? FzfPickerOpts
M.command_history = function(opts)

--- @param opts? FzfPickerOpts
M.quickfix_list = function(opts)

--- @param opts? FzfPickerOpts
M.quickfix_stack = function(opts)

--- @param opts? FzfPickerOpts
M.buffer_lines = function(opts)

--- @param opts? FzfPickerOpts
M.git_status = function(opts)

--- @param opts? FzfPickerOpts
M.files = function(opts)

--- @param opts? FzfPickerOpts
M.help_tags = function(opts)

--- @class FzfKeymapsOpts : FzfPickerOpts
--- @field mode? string vim mode whose mappings are listed, defaults to the current mode

--- @param opts? FzfKeymapsOpts
M.keymaps = function(opts)

--- @param opts? FzfPickerOpts
M.colorschemes = function(opts)

--- @param opts? FzfPickerOpts
M.diagnostics = function(opts)

--- @param opts? FzfPickerOpts
M.oldfiles = function(opts)

--- @param opts? FzfPickerOpts
M.search_history = function(opts)

--- @param opts? FzfPickerOpts
M.local_marks = function(opts)

--- @class FzfRgOpts : FzfPickerOpts
--- @field flags? string[] ripgrep flags placed before the query, e.g. { "-S", "-F" }
--- @field query? string initial query evaluated as rg arguments before `--` and pattern after, defaults to `-- ''`
--- @field include? string[] regexes a result entry must match to be listed
--- @field exclude? string[] regexes a result entry must not match
--- @field bind_start? string fzf action run on start, e.g. "backward-char"

--- @param opts? FzfRgOpts
M.rg = function(opts)

--- @param opts? FzfPickerOpts picker options applied to every select
--- @return fun(items: any[], select_opts?: vim.ui.select.Opts, on_choice: fun(item: any, idx: integer?))
M.ui_select_with = function(opts)

--- @generic T
--- @param items T[]
--- @param opts? vim.ui.select.Opts
--- @param on_choice fun(item: T?, idx: integer?)
M.ui_select = function(items, opts, on_choice)

M.replay = function()

--- @param path string path to a script, or a bundled script name
--- @param config? table<string, any>
--- @return string
M.script = function(path, config)

--- @param entry string
--- @param delimiter? string
--- @return string[]
M.parse_entry = function(entry, delimiter)

--- @class FzfEntryCodec
--- @field delimiter string default single-character entry delimiter
--- @field escape string internal placeholder standing in for the delimiter and newlines
--- @field encode fun(content: string, delimiter?: string): string
--- @field fields fun(entry: string, delimiter?: string): string[]
--- @field entry fun(fields: string[], delimiter?: string): string

M.codec = FzfEntryCodec
```

## Autocommand events

- `FzfOpen` — after the picker window opens; `data = { winnr, bufnr }`.
