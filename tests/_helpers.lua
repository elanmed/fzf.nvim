local MiniTest = require "mini.test"

local M = {}

--- @class MockCall
--- @field name string
--- @field args any[]

--- @param target table<string, any>
--- @param overrides table<string, function>
--- @param store_name string?
M.mock_child = function(target, overrides, store_name)
  local originals = {}
  local calls = {}
  for name, replacement in pairs(overrides) do
    originals[name] = target[name]
    --- @param ... any
    rawset(target, name, function(...)
      local args = {}
      for index = 1, select("#", ...) do
        local arg = select(index, ...)
        if type(arg) == "function" then
          arg = "<function>"
        end
        args[index] = arg
      end
      table.insert(calls, { name = name, args = args })
      return replacement(...)
    end)
  end

  if store_name ~= nil then
    _G[store_name] = calls
  end

  return calls, originals
end

--- @param child any
--- @param store_name string
--- @return MockCall[]
M.get_calls = function(child, store_name)
  return child.lua_get(("_G.%s"):format(store_name))
end

M.stub_notify = function()
  return require("tests._helpers").mock_child(vim, { notify = function() end }, "notifications")
end

M.expect_eventually = MiniTest.new_expectation(
  "eventually matching value",
  function(get_value, expected)
    return vim.wait(1000, function()
      return vim.deep_equal(get_value(), expected)
    end, 10)
  end,
  function(get_value, expected)
    return string.format(
      "Observed: %s\nExpected: %s",
      vim.inspect(get_value()),
      vim.inspect(expected)
    )
  end
)

M.expect_json = MiniTest.new_expectation("decoded JSON matching value", function(encoded, expected)
  local ok, decoded = pcall(vim.json.decode, encoded)
  return ok and vim.deep_equal(decoded, expected)
end, function(encoded, expected)
  return string.format("JSON: %s\nExpected: %s", encoded, vim.inspect(expected))
end)

M.expect_lines = MiniTest.new_expectation("file lines matching value", function(path, expected)
  return vim.deep_equal(vim.fn.readfile(path), expected)
end, function(path, expected)
  return string.format(
    "File: %s\nObserved: %s\nExpected: %s",
    path,
    vim.inspect(vim.fn.readfile(path)),
    vim.inspect(expected)
  )
end)

--- @param child any
--- @return { name: string, cursor: integer[] }
M.buffer_state = function(child)
  return child.lua_func(function()
    return {
      name = vim.api.nvim_buf_get_name(0),
      cursor = vim.api.nvim_win_get_cursor(0),
    }
  end)
end

M.expect_buffer = MiniTest.new_expectation(
  "current buffer matching value",
  function(child, expected)
    return vim.wait(1000, function()
      local state = M.buffer_state(child)
      if state.name ~= expected.name then
        return false
      end
      return expected.cursor == nil or vim.deep_equal(state.cursor, expected.cursor)
    end, 10)
  end,
  function(child, expected)
    return string.format(
      "Observed: %s\nExpected: %s",
      vim.inspect(M.buffer_state(child)),
      vim.inspect(expected)
    )
  end
)

--- @param child any
--- @return { items: { filename: string?, lnum: integer, col: integer }[], quickfix_open: boolean }
M.quickfix_state = function(child)
  return child.lua_func(function()
    local items = {}
    for _, item in ipairs(vim.fn.getqflist()) do
      table.insert(items, {
        filename = vim.fs.relpath(vim.fs.abspath ".", vim.fn.bufname(item.bufnr)),
        lnum = item.lnum,
        col = item.col,
      })
    end
    local quickfix_open = false
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if vim.bo[vim.api.nvim_win_get_buf(win)].buftype == "quickfix" then
        quickfix_open = true
      end
    end
    return { items = items, quickfix_open = quickfix_open }
  end)
end

M.expect_quickfix = MiniTest.new_expectation(
  "quickfix list matching value",
  function(child, expected)
    return vim.wait(1000, function()
      return vim.deep_equal(M.quickfix_state(child), expected)
    end, 10)
  end,
  function(child, expected)
    return string.format(
      "Observed: %s\nExpected: %s",
      vim.inspect(M.quickfix_state(child)),
      vim.inspect(expected)
    )
  end
)

M.make_temp_dir = function()
  local dir = vim.fn.tempname()
  vim.fs.mkdir(dir, { parents = true })
  MiniTest.finally(function()
    vim.fs.rm(dir, { recursive = true, force = true })
  end)

  return dir
end

return M
