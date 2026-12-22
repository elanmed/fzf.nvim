local M = {}

local DEFAULT_DELIMITER = "|"
local HISTORY_LIMIT = 15

--- @param level vim.log.levels
--- @param msg string
--- @param ... any
local notify = function(level, msg, ...)
  vim.notify(("[fzf-nvim]: " .. msg):format(...), level)
end

--- @param callback fun(...: any): any
--- @return fun(...: any): nil
local cb_async = function(callback)
  return function(...)
    local arguments = { ... }
    vim.async
      .run(function()
        return callback(unpack(arguments))
      end)
      :raise_on_error()
  end
end

local ensure_main_loop = function()
  vim.async.sleep(0)
end

--- @param name string
--- @return string?
local resolve_script = function(name)
  local relative = ("lua/fzf/scripts/%s.lua"):format(name)
  return vim.api.nvim_get_runtime_file(relative, false)[1]
end

--- @class FzfScriptCommand
--- @field path string
--- @field config table<string, any>
--- @field query? string shell-ready argument placed before the config, e.g. "{q}"

--- @param spec FzfScriptCommand
--- @return string
local script_command = function(spec)
  local parts = {
    "nvim",
    "-l",
    vim.fn.shellescape(spec.path),
    vim.fn.shellescape(vim.v.servername),
  }
  if spec.query ~= nil then
    table.insert(parts, spec.query)
  end
  table.insert(parts, vim.fn.shellescape(vim.json.encode(spec.config)))
  return table.concat(parts, " ")
end

--- @param entries string[]
--- @return string
local entries_command = function(entries)
  return ("echo %s"):format(vim.fn.shellescape(table.concat(entries, "\n")))
end

--- @class FzfShippedCommand
--- @field name string
--- @field config? table<string, any>
--- @field delimiter string

--- @param name string bundled script name
--- @return string? resolved path, nil after notifying when missing
local bundled_script = function(name)
  local path = resolve_script(name)
  if path == nil then
    notify(vim.log.levels.ERROR, "script not found: %s", name)
  end
  return path
end

--- @param spec FzfShippedCommand
--- @return string?
local bundled_command = function(spec)
  local path = bundled_script(spec.name)
  if path == nil then
    return nil
  end
  local config =
    vim.tbl_extend("force", vim.nonnil(spec.config, {}), { delimiter = spec.delimiter })
  return script_command { path = path, config = config }
end

--- @param source string|string[]|FzfScriptSource?
--- @param delimiter string
--- @return string?, boolean
local build_source = function(source, delimiter)
  if source == nil then
    return nil, true
  end
  if type(source) == "string" then
    return source, true
  end
  local script_source = source --[[@as FzfScriptSource]]
  if script_source.script ~= nil then
    local command = bundled_command {
      name = script_source.script,
      config = script_source.config,
      delimiter = delimiter,
    }
    return command, command ~= nil
  end
  local entries = source --[[@as string[] ]]
  return entries_command(entries), true
end

--- @async
--- @param binary string
--- @return boolean
local executable = function(binary)
  local dirs = vim.split(vim.nonnil(vim.env.PATH, ""), ":", { plain = true, trimempty = true })
  for _, dir in ipairs(dirs) do
    local access_err, accessible = vim.async.await(function(callback)
      vim.uv.fs_access(vim.fs.joinpath(dir, binary), vim.uv.constants.X_OK, callback)
    end)
    if access_err == nil and accessible then
      return true
    end
  end

  return false
end

--- @async
--- @param binary string
--- @return boolean
local warn_if_missing = function(binary)
  local available = executable(binary)
  ensure_main_loop()
  if not available then
    notify(vim.log.levels.WARN, "%s binary not found", binary)
  end
  return available
end

--- @param path string
--- @return vim.async.Task<string?, string[]?>
local read_lines = function(path)
  --- @return string?, string[]?
  return vim.async.run(function()
    --- @diagnostic disable: redundant-return-value
    local open_err, fd = vim.async.await(function(callback)
      vim.uv.fs_open(path, 0, 0, callback)
    end)
    if open_err ~= nil then
      return open_err, nil
    end

    local stat_err, stat = vim.async.await(2, vim.uv.fs_fstat, fd)
    if stat_err ~= nil then
      vim.async.await(2, vim.uv.fs_close, fd)
      return stat_err, nil
    end

    local content = ""
    local read_err = nil
    if stat.size > 0 then
      read_err, content = vim.async.await(4, vim.uv.fs_read, fd, stat.size, 0)
    end
    local close_err = vim.async.await(2, vim.uv.fs_close, fd)
    if read_err ~= nil then
      return read_err, nil
    end
    if close_err ~= nil then
      return close_err, nil
    end

    if content == "" then
      return nil, {}
    end
    local lines = vim.split(content, "\n", { plain = true })
    if lines[#lines] == "" then
      table.remove(lines)
    end

    return nil, lines
    --- @diagnostic enable: redundant-return-value
  end)
end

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

local augroup = vim.api.nvim_create_augroup("fzf-nvim", { clear = true })

--- @class FzfReplayState
--- @field opts FzfOpenOpts
--- @field query_file string

--- @type FzfReplayState?
local replay_state = nil

--- @param query_file string
--- @return string fzf bind that writes every query change to the query file
local query_bind = function(query_file)
  local command = ("change:transform(printf %%s {q} > %s)"):format(vim.fn.shellescape(query_file))
  return "--bind=" .. vim.fn.shellescape(command)
end

--- @async
--- @param opts FzfOpenOpts
--- @return boolean
local open_async = function(opts)
  if not warn_if_missing "fzf" then
    if opts.on_abort ~= nil then
      opts.on_abort()
    end
    return false
  end

  local height = vim.nonnil(opts.height, 0.5)
  local grid_height = vim.o.lines - vim.o.cmdheight

  --- @param lines integer
  local window_height = function(lines)
    return math.max(1, math.floor(lines * height))
  end

  local delimiter = vim.nonnil(opts.delimiter, DEFAULT_DELIMITER)
  local source, source_ok = build_source(opts.source, delimiter)
  if not source_ok then
    return false
  end

  local query_file = vim.fn.tempname()
  local options = vim.list_extend(
    { "fzf", ("--delimiter=%s"):format(vim.fn.shellescape(delimiter)), query_bind(query_file) },
    vim.nonnil(opts.options, {})
  )
  if opts.replayable ~= false then
    replay_state = { opts = vim.tbl_extend("force", {}, opts), query_file = query_file }
  end
  local bare_cmd = table.concat(options, " ")

  local sink_temp = vim.fn.tempname()

  local term_bufnr = vim.api.nvim_create_buf(false, true)
  vim.bo[term_bufnr].bufhidden = "delete"
  local term_winnr = vim.api.nvim_open_win(term_bufnr, true, {
    relative = "editor",
    anchor = "SW",
    row = grid_height,
    col = 0,
    width = vim.o.columns,
    height = window_height(grid_height),
  })

  vim.api.nvim_exec_autocmds("User", {
    pattern = "FzfOpen",
    data = { winnr = term_winnr, bufnr = term_bufnr },
  })

  vim.api.nvim_create_autocmd("VimResized", {
    group = augroup,
    callback = function()
      if not vim.api.nvim_win_is_valid(term_winnr) then
        return
      end

      local resized_height = vim.o.lines - vim.o.cmdheight
      vim.api.nvim_win_set_config(term_winnr, {
        relative = "editor",
        row = resized_height,
        col = 0,
        width = vim.o.columns,
        height = window_height(resized_height),
      })
    end,
  })

  if source ~= nil then
    bare_cmd = source .. " | " .. bare_cmd
  end

  vim.fn.jobstart(bare_cmd .. " > " .. sink_temp, {
    term = true,
    on_exit = cb_async(function()
      local read_err, chosen = vim.async.await(read_lines(sink_temp))
      vim.async.await(function(callback)
        vim.uv.fs_unlink(sink_temp, callback)
      end)
      ensure_main_loop()

      if vim.api.nvim_win_is_valid(term_winnr) then
        vim.api.nvim_win_close(term_winnr, true)
      end

      if read_err ~= nil then
        notify(vim.log.levels.ERROR, "failed to read fzf output: %s", read_err)
        return
      end
      if chosen == nil or #chosen == 0 then
        if opts.on_abort ~= nil then
          opts.on_abort()
        end
        return
      end

      if opts.sink ~= nil then
        opts.sink(chosen[1])
      elseif opts.sinklist ~= nil then
        opts.sinklist(chosen)
      end
    end),
  })
  vim.cmd.startinsert()
  return true
end

--- @param opts FzfOpenOpts
M.open = function(opts)
  local function run()
    return open_async(opts)
  end
  vim.async.run(run):raise_on_error()
end

--- @async
local replay_async = function()
  local state = replay_state
  if state == nil then
    notify(vim.log.levels.WARN, "no previous picker to replay")
    return
  end

  local read_err, lines = vim.async.await(read_lines(state.query_file))
  ensure_main_loop()

  local options = vim.list_extend({}, state.opts.options)
  if read_err == nil then
    local query = ""
    if lines ~= nil then
      query = vim.nonnil(lines[1], "")
    end
    --- @param option string
    options = vim.tbl_filter(function(option)
      return not vim.startswith(option, "--query=")
    end, options)
    vim.list_extend(options, { "--query=" .. vim.fn.shellescape(query) })
  end
  M.open(vim.tbl_extend("force", state.opts, { options = options }))
end

M.replay = function()
  local function run()
    return replay_async()
  end
  vim.async.run(run):raise_on_error()
end

--- @type table<string, table<string, any>>
local bundled_script_defaults = {
  delete_mark = { mark = "{1}" },
  delete_buffer = { bufnr = "{1}" },
  restore_git_file = { path = "{2}" },
}

--- @param path string path to a script, or a bundled script name
--- @param config? table<string, any>
--- @return string
M.script = function(path, config)
  local resolved = resolve_script(path)
  local defaults = {}
  if resolved ~= nil then
    defaults = vim.nonnil(bundled_script_defaults[path], {})
  end
  local script_config =
    vim.tbl_extend("force", { delimiter = DEFAULT_DELIMITER }, defaults, vim.nonnil(config, {}))
  return script_command { path = vim.nonnil(resolved, path), config = script_config }
end

--- @param entry string
--- @param delimiter? string
--- @return string[]
M.parse_entry = function(entry, delimiter)
  return vim.split(entry, vim.nonnil(delimiter, DEFAULT_DELIMITER), { plain = true })
end

--- @class FzfFileFields
--- @field filename_index integer
--- @field lnum_index? integer
--- @field col_index? integer

--- @param fields string[]
--- @param index integer?
--- @return integer
local field_position = function(fields, index)
  if index == nil then
    return 1
  end
  return math.max(1, vim.nonnil(tonumber(fields[index]), 1))
end

--- @class FzfFileSinklistOpts : FzfFileFields
--- @field delimiter string

--- @param opts FzfFileSinklistOpts
--- @return fun(entries: string[])
local file_sinklist = function(opts)
  return function(entries)
    local picks = vim.tbl_map(function(entry)
      local fields = M.parse_entry(entry, opts.delimiter)
      return {
        filename = fields[opts.filename_index],
        lnum_1i = field_position(fields, opts.lnum_index),
        col_1i = field_position(fields, opts.col_index),
      }
    end, entries)
    if #picks == 1 then
      vim.cmd.edit(vim.fn.fnameescape(picks[1].filename))
      if opts.lnum_index ~= nil then
        local lnum_1i = picks[1].lnum_1i
        local col_0i = picks[1].col_1i - 1
        vim.api.nvim_win_set_cursor(0, { lnum_1i, col_0i })
      end
      return
    end

    local qf_entries = vim.tbl_map(function(pick)
      return {
        filename = pick.filename,
        lnum = pick.lnum_1i,
        col = pick.col_1i,
        text = pick.filename,
      }
    end, picks)
    vim.fn.setqflist(qf_entries)
    vim.cmd.copen()
  end
end

--- @class FzfPickerSinks
--- @field sink? fun(entry: string)
--- @field sinklist? fun(entries: string[])

--- @class FzfJumpSinks : FzfFileFields
--- @field type "jump"

--- @class FzfCallbackSinks
--- @field type "callback"
--- @field sink? fun(entry: string, delimiter: string)
--- @field sinklist? fun(entries: string[], delimiter: string)

--- @class FzfPickerSpec
--- @field script string
--- @field config? table<string, any>
--- @field options? string[] picker flags, passed to fzf before the caller's options
--- @field sinks FzfJumpSinks|FzfCallbackSinks

--- @param sinks FzfJumpSinks|FzfCallbackSinks
--- @param delimiter string
--- @return FzfPickerSinks
local picker_sinks = function(sinks, delimiter)
  if sinks.type == "jump" then
    return {
      sinklist = file_sinklist {
        delimiter = delimiter,
        filename_index = sinks.filename_index,
        lnum_index = sinks.lnum_index,
        col_index = sinks.col_index,
      },
    }
  end

  local sink = nil
  local entry_callback = sinks.sink
  if entry_callback ~= nil then
    sink = function(entry)
      return entry_callback(entry, delimiter)
    end
  end
  local sinklist = nil
  local entries_callback = sinks.sinklist
  if entries_callback ~= nil then
    sinklist = function(entries)
      return entries_callback(entries, delimiter)
    end
  end
  return { sink = sink, sinklist = sinklist }
end

--- @param opts? FzfPickerOpts
--- @param spec FzfPickerSpec
local bundled_picker = function(opts, spec)
  local picker_opts = vim.nonnil(opts, {})
  local delimiter = vim.nonnil(picker_opts.delimiter, DEFAULT_DELIMITER)
  local source = bundled_command { name = spec.script, config = spec.config, delimiter = delimiter }
  if source == nil then
    return
  end

  local options = vim.list_extend(
    vim.list_extend({}, vim.nonnil(spec.options, {})),
    vim.nonnil(picker_opts.options, {})
  )
  local sinks = picker_sinks(spec.sinks, delimiter)
  M.open {
    source = source,
    options = options,
    delimiter = delimiter,
    height = picker_opts.height,
    sink = sinks.sink,
    sinklist = sinks.sinklist,
  }
end

--- @param content string
--- @return string content with the delimiter and newlines collapsed to the placeholder
local sanitize = function(content)
  local collapsed = table.concat(vim.split(content, "\n", { plain = true }), "¬")
  return table.concat(vim.split(collapsed, DEFAULT_DELIMITER, { plain = true }), "¬")
end

--- @generic T
--- @param items T[]
--- @param opts? vim.ui.select.Opts
--- @param on_choice fun(item: T?, idx: integer?)
M.ui_select = function(items, opts, on_choice)
  local select_opts = vim.nonnil(opts, {})
  local format_item = vim.nonnil(select_opts.format_item, tostring)
  local entries = {}
  for index, item in ipairs(items) do
    table.insert(entries, ("%d|%s"):format(index, sanitize(format_item(item))))
  end
  M.open {
    source = entries,
    options = {
      "--with-nth='{2}'",
      "--header=" .. vim.fn.shellescape(vim.nonnil(select_opts.prompt, "")),
    },
    replayable = false,
    sink = function(entry)
      local index = tonumber(M.parse_entry(entry)[1])
      if index == nil then
        on_choice(nil, nil)
        return
      end
      on_choice(items[index], index)
    end,
    on_abort = function()
      on_choice(nil, nil)
    end,
  }
end

--- @param opts? FzfPickerOpts
M.global_marks = function(opts)
  bundled_picker(opts, {
    script = "global_marks",
    sinks = { type = "jump", filename_index = 3, lnum_index = 2 },
  })
end

--- @param opts? FzfPickerOpts
M.buffers = function(opts)
  bundled_picker(opts, { script = "get_buffers", sinks = { type = "jump", filename_index = 2 } })
end

--- @param opts? FzfPickerOpts
M.registers = function(opts)
  bundled_picker(opts, {
    script = "get_registers",
    sinks = {
      type = "callback",
      sink = function(entry, delimiter)
        local reg = M.parse_entry(entry, delimiter)[1]
        local value = vim.fn.getreg(reg)
        vim.fn.setreg("", value)
        vim.fn.setreg("+", value)
      end,
    },
  })
end

--- @param opts? FzfPickerOpts
M.command_history = function(opts)
  bundled_picker(opts, {
    script = "get_command_history",
    config = { limit = HISTORY_LIMIT },
    sinks = {
      type = "callback",
      sink = function(entry, delimiter)
        vim.api.nvim_feedkeys(":" .. entry .. "\n", "n", false)
      end,
    },
  })
end

--- @param opts? FzfPickerOpts
M.quickfix_list = function(opts)
  vim.cmd.cclose()
  bundled_picker(opts, {
    script = "get_qf_list",
    sinks = { type = "jump", filename_index = 1, lnum_index = 2, col_index = 3 },
  })
end

--- @param opts? FzfPickerOpts
M.quickfix_stack = function(opts)
  bundled_picker(opts, {
    script = "get_qf_stack",
    sinks = {
      type = "callback",
      sink = function(entry, delimiter)
        local qf_id = M.parse_entry(entry, delimiter)[1]
        vim.cmd.chistory(qf_id)
        vim.cmd.copen()
      end,
    },
  })
end

--- @param opts? FzfPickerOpts
M.buffer_lines = function(opts)
  local bufnr = vim.api.nvim_get_current_buf()
  bundled_picker(opts, {
    script = "get_lines",
    config = { bufnr = bufnr },
    sinks = {
      type = "callback",
      sinklist = function(entries, delimiter)
        local fields = M.parse_entry(entries[#entries], delimiter)
        local lnum_1i = #fields > 1 and tonumber(fields[1]) or nil
        if lnum_1i == nil then
          return
        end

        local query = entries[1]
        if #entries == 1 then
          query = ""
        end

        local line =
          vim.nonnil(vim.api.nvim_buf_get_lines(bufnr, lnum_1i - 1, lnum_1i, false)[1], "")
        local col_0i = 0
        local positions = vim.fn.matchfuzzypos({ line }, query)[2]
        if query ~= "" and #positions > 0 then
          col_0i = vim.str_byteindex(line, "utf-32", positions[1][1])
        end
        vim.api.nvim_win_set_cursor(0, { lnum_1i, col_0i })
      end,
    },
  })
end

--- @param line string
--- @return integer?
local hunk_new_start = function(line)
  if not vim.startswith(line, "@@") then
    return nil
  end
  local range = vim.nonnil(vim.split(line, " ", { plain = true })[3], "")
  local start = vim.split(range, ",", { plain = true })[1]
  return tonumber(vim.nonnil(start, ""):sub(2))
end

--- @async
--- @param file string
--- @return integer
local first_changed_line = function(file)
  local result = vim.async.await(
    3,
    vim.system,
    { "git", "diff", "--unified=0", "HEAD", "--", file },
    { text = true }
  ) --[[@as vim.SystemCompleted]]
  ensure_main_loop()
  if result.code ~= 0 then
    notify(vim.log.levels.ERROR, "git diff failed: %s", vim.trim(result.stderr))
    return 1
  end

  for _, line in ipairs(vim.split(result.stdout, "\n", { plain = true })) do
    local start = hunk_new_start(line)
    if start ~= nil then
      return math.max(1, start)
    end
  end
  return 1
end

--- @async
--- @param file string
local edit_first_hunk = function(file)
  vim.cmd.edit(vim.fn.fnameescape(file))
  local lnum_1i = first_changed_line(file)
  ensure_main_loop()
  vim.api.nvim_win_set_cursor(0, { lnum_1i, 0 })
end

--- @param opts? FzfPickerOpts
M.git_status = function(opts)
  bundled_picker(opts, {
    script = "get_git_status",
    sinks = {
      type = "callback",
      --- @async
      --- @param entries string[]
      --- @param delimiter string
      sinklist = function(entries, delimiter)
        if #entries > 1 then
          return file_sinklist { delimiter = delimiter, filename_index = 2 }(entries)
        end

        local fields = M.parse_entry(entries[1], delimiter)
        return edit_first_hunk(vim.nonnil(fields[2], entries[1]))
      end,
    },
  })
end

--- @param opts? FzfPickerOpts
M.files = function(opts)
  bundled_picker(opts, { script = "get_files", sinks = { type = "jump", filename_index = 1 } })
end

--- @param opts? FzfPickerOpts
M.help_tags = function(opts)
  bundled_picker(opts, {
    script = "get_help_tags",
    sinks = {
      type = "callback",
      sink = function(entry, delimiter)
        local tag = M.parse_entry(entry, delimiter)[1]
        if tag == nil or tag == "" then
          return
        end
        vim.cmd.help(vim.fn.escape(tag, "\\%"))
      end,
    },
  })
end

--- @param mode string
--- @return string mode accepted by nvim_get_keymap
local keymap_mode = function(mode)
  local first = mode:sub(1, 1)
  if vim.tbl_contains({ "n", "v", "x", "s", "o", "i", "l", "c", "t" }, first) then
    return first
  end
  if first == "V" or mode:byte(1) == 22 then
    return "v"
  end
  return "n"
end

--- @class FzfKeymapsOpts : FzfPickerOpts
--- @field mode? string vim mode whose mappings are listed, e.g. "n" or "i", defaults to the current mode

--- @param opts? FzfKeymapsOpts
M.keymaps = function(opts)
  local picker_opts = vim.nonnil(opts, {})
  bundled_picker(picker_opts, {
    script = "get_keymaps",
    config = { mode = keymap_mode(vim.nonnil(picker_opts.mode, vim.api.nvim_get_mode().mode)) },
    sinks = {
      type = "callback",
      --- @param entry string
      sink = function(entry, delimiter)
        local rhs = M.parse_entry(entry, delimiter)[4]
        if rhs == nil then
          return
        end
        if vim.startswith(rhs, ":") then
          rhs = rhs:sub(2)
        end
        if vim.endswith(rhs, "<CR>") then
          rhs = rhs:sub(1, #rhs - 4)
        end
        vim.api.nvim_feedkeys(":" .. rhs, "n", false)
      end,
    },
  })
end

--- @param opts? FzfPickerOpts
M.colorschemes = function(opts)
  bundled_picker(opts, {
    script = "get_colorschemes",
    sinks = {
      type = "callback",
      --- @param entry string
      sink = function(entry, delimiter)
        local name = M.parse_entry(entry, delimiter)[1]
        if name == nil or name == "" then
          return
        end
        if not pcall(vim.cmd.colorscheme, name) then
          notify(vim.log.levels.ERROR, "failed to apply colorscheme: %s", name)
        end
      end,
    },
  })
end

--- @param opts? FzfPickerOpts
M.diagnostics = function(opts)
  bundled_picker(opts, {
    script = "get_diagnostics",
    config = { bufnr = vim.api.nvim_get_current_buf() },
    sinks = { type = "jump", filename_index = 1, lnum_index = 2, col_index = 3 },
  })
end

--- @param opts? FzfPickerOpts
M.oldfiles = function(opts)
  bundled_picker(opts, { script = "get_oldfiles", sinks = { type = "jump", filename_index = 1 } })
end

--- @param opts? FzfPickerOpts
M.search_history = function(opts)
  bundled_picker(opts, {
    script = "get_search_history",
    config = { limit = HISTORY_LIMIT },
    sinks = {
      type = "callback",
      --- @param entry string
      sink = function(entry, delimiter)
        vim.api.nvim_feedkeys("/" .. entry, "n", false)
      end,
    },
  })
end

--- @class FzfLocalMarkPick
--- @field name string
--- @field lnum_1i integer

--- @param opts? FzfPickerOpts
M.local_marks = function(opts)
  local bufnr = vim.api.nvim_get_current_buf()
  bundled_picker(opts, {
    script = "get_local_marks",
    config = { bufnr = bufnr },
    sinks = {
      type = "callback",
      --- @param entries string[]
      sinklist = function(entries, delimiter)
        local picks = vim.tbl_map(
          --- @param entry string
          --- @return FzfLocalMarkPick
          function(entry)
            local fields = M.parse_entry(entry, delimiter)
            return {
              name = vim.nonnil(fields[1], ""),
              lnum_1i = field_position(fields, 2),
            }
          end,
          entries
        )
        local filename = vim.api.nvim_buf_get_name(bufnr)
        if filename == "" then
          return
        end

        if #picks == 1 then
          if vim.api.nvim_get_current_buf() ~= bufnr then
            vim.cmd.edit(vim.fn.fnameescape(filename))
          end
          vim.api.nvim_win_set_cursor(0, { picks[1].lnum_1i, 0 })
          return
        end

        vim.fn.setqflist(vim.tbl_map(
          --- @param pick FzfLocalMarkPick
          function(pick)
            return { filename = filename, lnum = pick.lnum_1i, col = 1, text = pick.name }
          end,
          picks
        ))
        vim.cmd.copen()
      end,
    },
  })
end

--- @class FzfRgOpts : FzfPickerOpts
--- @field flags? string[] ripgrep flags placed before the query, e.g. { "-S", "-F" }
--- @field query? string initial query
--- @field include? string[] regexes a result entry must match to be listed
--- @field exclude? string[] regexes a result entry must not match
--- @field bind_start? string fzf action run on start, e.g. "backward-char"

--- @param opts? FzfRgOpts
M.rg = function(opts)
  cb_async(function()
    if not warn_if_missing "rg" then
      return
    end

    local picker_opts = vim.nonnil(opts, {})
    local delimiter = vim.nonnil(picker_opts.delimiter, DEFAULT_DELIMITER)
    local path = bundled_script "get_rg_results"
    if path == nil then
      return
    end

    local config = {
      flags = picker_opts.flags,
      include = picker_opts.include,
      exclude = picker_opts.exclude,
      delimiter = delimiter,
    }
    local reload = script_command { path = path, config = config, query = "{q}" }
    local start = "start:unbind(ctrl-r)"
    if picker_opts.bind_start ~= nil then
      start = start .. "+" .. picker_opts.bind_start
    end
    local rg_query_file = vim.fn.shellescape(vim.fn.tempname())
    local fzf_query_file = vim.fn.shellescape(vim.fn.tempname())
    local to_fzf = (
      "ctrl-f:unbind(change,ctrl-f)"
      .. "+change-prompt(fzf> )"
      .. "+enable-search"
      .. "+rebind(ctrl-r)"
      .. "+transform-query(echo {q} > %s; cat %s 2>/dev/null)"
    ):format(rg_query_file, fzf_query_file)
    local to_rg = (
      "ctrl-r:unbind(ctrl-r)"
      .. "+change-prompt(ripgrep> )"
      .. "+disable-search"
      .. "+transform-query(echo {q} > %s; cat %s 2>/dev/null)"
      .. "+rebind(change,ctrl-f)"
      .. "+reload(%s)"
    ):format(fzf_query_file, rg_query_file, reload)

    local query = vim.nonnil(picker_opts.query, "")
    local options = {
      "--with-shell='/bin/sh -c'",
      "--disabled",
      "--prompt=" .. vim.fn.shellescape "ripgrep> ",
      "--bind=" .. vim.fn.shellescape(start),
      "--bind=" .. vim.fn.shellescape("change:reload(sleep 0.05; " .. reload .. ")"),
      "--bind=" .. vim.fn.shellescape(to_fzf),
      "--bind=" .. vim.fn.shellescape(to_rg),
    }
    if query ~= "" then
      table.insert(options, "--query=" .. vim.fn.shellescape(query))
    end
    M.open {
      source = script_command {
        path = path,
        config = config,
        query = vim.fn.shellescape(query),
      },
      options = vim.list_extend(vim.list_extend({}, options), vim.nonnil(picker_opts.options, {})),
      delimiter = delimiter,
      height = vim.nonnil(picker_opts.height, 1),
      sinklist = file_sinklist {
        delimiter = delimiter,
        filename_index = 1,
        lnum_index = 2,
        col_index = 3,
      },
    }
  end)()
end

return M
