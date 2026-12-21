local MiniTest = require "mini.test"
local new_set = MiniTest.new_set
local child = MiniTest.new_child_neovim()
local test_helpers = require "tests._helpers"

local binaries = { "fzf", "rg", "bat" }

--- @return string[]
local function health_report()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_get_name(buf) == "health://" then
      return vim.api.nvim_buf_get_lines(buf, 0, -1, false)
    end
  end

  return {}
end

--- @param report string[]
--- @return string[]
local function health_section(report)
  for index, line in ipairs(report) do
    if line == "fzf.nvim ~" then
      return vim.list_slice(report, index + 1, #report)
    end
  end

  return {}
end

--- @param binary string
--- @return string
local function binary_version_line(binary)
  return vim.nonnil(
    vim.split(vim.trim(vim.fn.system { binary, "--version" }), "\n", { plain = true })[1],
    ""
  )
end

local T = new_set {
  hooks = {
    pre_case = function()
      child.restart { "-u", "scripts/minimal_init.lua" }
    end,
    post_once = child.stop,
  },
}

T["check()"] = new_set()

T["check()"]["reports fzf, rg and bat presence and versions"] = function()
  for _, binary in ipairs(binaries) do
    if vim.fn.executable(binary) ~= 1 then
      MiniTest.skip "requires fzf, rg and bat"
    end
  end

  local expected = vim.tbl_map(
    --- @param binary_arg string
    function(binary_arg)
      return ("- ✅ OK %s: %s"):format(binary_arg, binary_version_line(binary_arg))
    end,
    binaries
  )
  table.insert(expected, "")

  child.cmd "checkhealth fzf"

  test_helpers.expect_eventually(function()
    return health_section(child.lua_func(health_report))
  end, expected)
end

T["check()"]["warns about missing fzf, rg and bat"] = function()
  child.lua [[vim.env.PATH = "/nonexistent"]]

  child.cmd "checkhealth fzf"

  test_helpers.expect_eventually(function()
    return health_section(child.lua_func(health_report))
  end, {
    "- ⚠️ WARNING fzf: not found",
    "- ⚠️ WARNING rg: not found",
    "- ⚠️ WARNING bat: not found",
    "",
  })
end

return T
