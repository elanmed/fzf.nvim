local M = {}

--- @param level vim.log.levels
--- @param msg string
--- @param ... any
local notify = function(level, msg, ...)
  vim.notify(("[fzf-nvim]: " .. msg):format(...), level)
end

--- @param binary string
--- @return boolean
local binary_available = function(binary)
  if vim.fn.executable(binary) ~= 1 then
    notify(vim.log.levels.WARN, "%s binary not found", binary)
    return false
  end

  return true
end

--- @class FzfOpenOpts
--- @field source? string|string[]
--- @field options? string[]
--- @field height? number fraction of the editor height, 0 to 1
--- @field sink? fun(entry: string)
--- @field sinklist? fun(entries: string[])

local augroup = vim.api.nvim_create_augroup("fzf-nvim", { clear = true })

--- @param opts FzfOpenOpts
M.open = function(opts)
  if not binary_available "fzf" then
    return
  end

  local height = opts.height or 0.5
  local grid_height = vim.o.lines - vim.o.cmdheight

  --- @param lines integer
  local window_height = function(lines)
    return math.max(1, math.floor(lines * height))
  end

  local sink_temp = vim.fn.tempname()
  vim.fn.writefile({}, sink_temp)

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

  local source = (function()
    local source_arg = opts.source
    if type(source_arg) == "string" then
      return source_arg
    end
    if type(source_arg) == "table" then
      return ("echo %s"):format(vim.fn.shellescape(table.concat(source_arg, "\n")))
    end
    return nil
  end)()

  local options = vim.list_extend({ "fzf" }, opts.options or {})
  local bare_cmd = table.concat(options, " ")
  if source ~= nil then
    bare_cmd = source .. " | " .. bare_cmd
  end

  vim.fn.jobstart(bare_cmd .. " > " .. sink_temp, {
    term = true,
    on_exit = function()
      if vim.api.nvim_win_is_valid(term_winnr) then
        vim.api.nvim_win_close(term_winnr, true)
      end

      local chosen = vim.fn.readfile(sink_temp)
      vim.fn.delete(sink_temp)
      if #chosen == 0 then
        return
      end

      if opts.sink ~= nil then
        opts.sink(chosen[1])
      elseif opts.sinklist ~= nil then
        opts.sinklist(chosen)
      end
    end,
  })
  vim.cmd.startinsert()
end

return M
