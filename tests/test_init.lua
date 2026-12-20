local MiniTest = require "mini.test"
local new_set = MiniTest.new_set
local child = MiniTest.new_child_neovim()
local test_helpers = require "tests._helpers"

--- @class FakeFzf
--- @field dir string
--- @field bin string
--- @field args_file string
--- @field stdin_file string
--- @field emit_file string
--- @field release_file string
--- @field done_file string

--- @class OpenFixtureOpts
--- @field source? string|string[]
--- @field options? string[]
--- @field height? number
--- @field sink_mode "none"|"sink"|"sinklist"

--- @class OpenRecordingOpts
--- @field source? string|string[]
--- @field options? string[]
--- @field height? number
--- @field sink? fun(entry: string)
--- @field sinklist? fun(entries: string[])

--- @class FloatWindowConfig
--- @field relative string
--- @field anchor string
--- @field row integer
--- @field col integer
--- @field width integer
--- @field height integer
--- @field border string|string[]
--- @field title? string[][]
--- @field buftype string

--- @class FloatWindowIds
--- @field winnr integer
--- @field bufnr integer

local fake

--- @return FakeFzf
local function make_fake_fzf()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  local fake_fzf = {
    dir = dir,
    bin = vim.fs.joinpath(dir, "bin"),
    args_file = vim.fs.joinpath(dir, "args"),
    stdin_file = vim.fs.joinpath(dir, "stdin"),
    emit_file = vim.fs.joinpath(dir, "emit"),
    release_file = vim.fs.joinpath(dir, "release"),
    done_file = vim.fs.joinpath(dir, "done"),
  }
  vim.fn.mkdir(fake_fzf.bin, "p")

  local script = [[
#!/usr/bin/env bash
: > "$FAKE_FZF_ARGS_FILE"
for arg in "$@"; do
  printf '%s\n' "$arg" >> "$FAKE_FZF_ARGS_FILE"
done
cat > "$FAKE_FZF_STDIN_FILE"
for ((i = 0; i < 1000; i++)); do
  [ -e "$FAKE_FZF_RELEASE_FILE" ] && break
  sleep 0.01
done
if [ -f "$FAKE_FZF_EMIT_FILE" ]; then
  cat "$FAKE_FZF_EMIT_FILE"
fi
touch "$FAKE_FZF_DONE_FILE"
]]
  local fzf_path = vim.fs.joinpath(fake_fzf.bin, "fzf")
  vim.fn.writefile(vim.split(vim.trim(script), "\n", { plain = true }), fzf_path)
  vim.fn.setfperm(fzf_path, "rwxr-xr-x")

  return fake_fzf
end

--- @param fake_fzf FakeFzf
local function use_fake_fzf(fake_fzf)
  vim.env.PATH = fake_fzf.bin .. ":" .. vim.env.PATH
  vim.env.FAKE_FZF_ARGS_FILE = fake_fzf.args_file
  vim.env.FAKE_FZF_STDIN_FILE = fake_fzf.stdin_file
  vim.env.FAKE_FZF_EMIT_FILE = fake_fzf.emit_file
  vim.env.FAKE_FZF_RELEASE_FILE = fake_fzf.release_file
  vim.env.FAKE_FZF_DONE_FILE = fake_fzf.done_file
end

local function release_fzf()
  vim.fn.writefile({}, fake.release_file)
end

local function configure_on_open()
  _G.open_events = {}
  vim.api.nvim_create_autocmd("User", {
    pattern = "FzfOpen",
    --- @param ev any
    callback = function(ev)
      table.insert(_G.open_events, ev.data)
      vim.api.nvim_win_set_config(ev.data.winnr, { border = "single", title = "Marks" })
    end,
  })
end

--- @param open_opts OpenFixtureOpts
local function open_with_recording_sinks(open_opts)
  _G.sink_calls = {}
  _G.sinklist_calls = {}
  --- @param entry string
  local sink = function(entry)
    table.insert(_G.sink_calls, entry)
  end
  --- @param entries string[]
  local sinklist = function(entries)
    table.insert(_G.sinklist_calls, entries)
  end

  --- @type OpenRecordingOpts
  local opts = {
    source = open_opts.source,
    options = open_opts.options,
    height = open_opts.height,
  }
  if open_opts.sink_mode == "sink" then
    opts.sink = sink
  elseif open_opts.sink_mode == "sinklist" then
    opts.sinklist = sinklist
  end

  require("fzf").open(opts)
end

--- @return FloatWindowConfig|false
local function float_window_config()
  --- @param win integer
  local float_wins = vim.tbl_filter(function(win)
    return vim.api.nvim_win_get_config(win).relative ~= ""
  end, vim.api.nvim_list_wins())
  if #float_wins == 0 then
    return false
  end

  local config = vim.api.nvim_win_get_config(float_wins[1])
  return {
    relative = config.relative,
    anchor = config.anchor,
    row = config.row,
    col = config.col,
    width = config.width,
    height = config.height,
    border = config.border,
    title = config.title,
    buftype = vim.bo[vim.api.nvim_win_get_buf(float_wins[1])].buftype,
  }
end

--- @return FloatWindowIds|false
local function float_window_ids()
  --- @param win integer
  local float_wins = vim.tbl_filter(function(win)
    return vim.api.nvim_win_get_config(win).relative ~= ""
  end, vim.api.nvim_list_wins())
  if #float_wins == 0 then
    return false
  end

  return { winnr = float_wins[1], bufnr = vim.api.nvim_win_get_buf(float_wins[1]) }
end

local T = new_set {
  hooks = {
    pre_case = function()
      child.restart { "-u", "scripts/minimal_init.lua" }
      child.o.lines = 50
      child.o.columns = 120
      child.lua_func(test_helpers.stub_notify)
      fake = make_fake_fzf()
      child.lua_func(use_fake_fzf, fake)
    end,
    post_case = function()
      release_fzf()
      vim.wait(1000, function()
        return vim.fn.filereadable(fake.done_file) == 1
      end, 10)
      vim.fn.delete(fake.dir, "rf")
    end,
    post_once = child.stop,
  },
}

T["open()"] = new_set()

T["open()"]["opens a bottom-anchored window at half the editor height with a terminal buffer"] = function()
  child.lua_func(open_with_recording_sinks, {
    source = { "alpha" },
    height = 0.5,
    sink_mode = "none",
  })

  test_helpers.expect_eventually(function()
    return child.lua_func(float_window_config)
  end, {
    relative = "editor",
    anchor = "SW",
    row = 49,
    col = 0,
    width = 120,
    height = 24,
    border = "none",
    buftype = "terminal",
  })
end

T["open()"]["opens the window at the full editor height"] = function()
  child.lua_func(open_with_recording_sinks, {
    source = { "alpha" },
    height = 1,
    sink_mode = "none",
  })

  test_helpers.expect_eventually(function()
    return child.lua_func(float_window_config)
  end, {
    relative = "editor",
    anchor = "SW",
    row = 49,
    col = 0,
    width = 120,
    height = 49,
    border = "none",
    buftype = "terminal",
  })
end

T["open()"]["resizes the window to the new editor size on VimResized"] = function()
  child.lua_func(open_with_recording_sinks, {
    source = { "alpha" },
    height = 0.5,
    sink_mode = "none",
  })

  child.o.lines = 60
  child.o.columns = 130

  test_helpers.expect_eventually(function()
    return child.lua_func(float_window_config)
  end, {
    relative = "editor",
    anchor = "SW",
    row = 59,
    col = 0,
    width = 130,
    height = 29,
    border = "none",
    buftype = "terminal",
  })
end

T["open()"]["exposes the window and buffer in the FzfOpen user event"] = function()
  child.lua_func(configure_on_open)
  child.lua_func(open_with_recording_sinks, {
    source = { "alpha" },
    height = 0.5,
    sink_mode = "none",
  })

  test_helpers.expect_eventually(function()
    return child.lua_func(float_window_config)
  end, {
    relative = "editor",
    anchor = "SW",
    row = 49,
    col = 0,
    width = 120,
    height = 24,
    border = { "┌", "─", "┐", "│", "┘", "─", "└", "│" },
    title = { { "Marks" } },
    buftype = "terminal",
  })
  MiniTest.expect.equality(child.lua_get "_G.open_events", { child.lua_func(float_window_ids) })
end

T["open()"]["ends above the command line when cmdheight is larger"] = function()
  child.o.cmdheight = 2
  child.lua_func(open_with_recording_sinks, {
    source = { "alpha" },
    height = 0.5,
    sink_mode = "none",
  })

  test_helpers.expect_eventually(function()
    return child.lua_func(float_window_config)
  end, {
    relative = "editor",
    anchor = "SW",
    row = 48,
    col = 0,
    width = 120,
    height = 24,
    border = "none",
    buftype = "terminal",
  })
end

T["open()"]["hands the chosen entry to sink"] = function()
  vim.fn.writefile({ "alpha", "beta" }, fake.emit_file)
  release_fzf()
  child.lua_func(open_with_recording_sinks, {
    source = { "alpha", "beta" },
    height = 0.5,
    sink_mode = "sink",
  })

  test_helpers.expect_eventually(function()
    return child.lua_get "_G.sink_calls"
  end, { "alpha" })
  MiniTest.expect.equality(child.lua_get "_G.sinklist_calls", {})
  MiniTest.expect.equality(test_helpers.get_calls(child, "notifications"), {})
  MiniTest.expect.equality(vim.fn.readfile(fake.args_file), {})
  MiniTest.expect.equality(vim.fn.readfile(fake.stdin_file), { "alpha", "beta" })
  MiniTest.expect.equality(child.lua_func(float_window_config), false)
end

T["open()"]["hands all chosen entries to sinklist"] = function()
  vim.fn.writefile({ "alpha", "beta" }, fake.emit_file)
  release_fzf()
  child.lua_func(open_with_recording_sinks, {
    source = { "alpha", "beta" },
    height = 0.5,
    sink_mode = "sinklist",
  })

  test_helpers.expect_eventually(function()
    return child.lua_get "_G.sinklist_calls"
  end, { { "alpha", "beta" } })
  MiniTest.expect.equality(child.lua_get "_G.sink_calls", {})
end

T["open()"]["aborts silently when nothing is chosen"] = function()
  child.lua_func(open_with_recording_sinks, {
    source = { "alpha" },
    height = 0.5,
    sink_mode = "sinklist",
  })

  test_helpers.expect_eventually(function()
    return child.lua_func(float_window_config) ~= false
  end, true)
  release_fzf()
  test_helpers.expect_eventually(function()
    return child.lua_func(float_window_config)
  end, false)
  MiniTest.expect.equality(child.lua_get "_G.sinklist_calls", {})
  MiniTest.expect.equality(test_helpers.get_calls(child, "notifications"), {})
end

T["open()"]["warns and opens no window when fzf is missing"] = function()
  child.lua [[vim.env.PATH = "/nonexistent"]]
  child.lua_func(open_with_recording_sinks, {
    source = { "alpha" },
    height = 0.5,
    sink_mode = "sink",
  })

  test_helpers.expect_eventually(function()
    return test_helpers.get_calls(child, "notifications")
  end, {
    { name = "notify", args = { "[fzf-nvim]: fzf binary not found", vim.log.levels.WARN } },
  })
  MiniTest.expect.equality(child.lua_func(float_window_config), false)
end

T["open()"]["passes caller options to fzf"] = function()
  vim.fn.writefile({ "alpha" }, fake.emit_file)
  release_fzf()
  child.lua_func(open_with_recording_sinks, {
    source = { "alpha" },
    options = { "--multi", "--bind='tab:select+up'" },
    height = 0.5,
    sink_mode = "sink",
  })

  test_helpers.expect_eventually(function()
    return child.lua_get "_G.sink_calls"
  end, { "alpha" })
  MiniTest.expect.equality(vim.fn.readfile(fake.args_file), { "--multi", "--bind=tab:select+up" })
end

T["open()"]["feeds a shell-command source to fzf"] = function()
  vim.fn.writefile({ "from shell" }, fake.emit_file)
  release_fzf()
  child.lua_func(open_with_recording_sinks, {
    source = "printf 'from shell\\n'",
    height = 0.5,
    sink_mode = "sink",
  })

  test_helpers.expect_eventually(function()
    return child.lua_get "_G.sink_calls"
  end, { "from shell" })
  MiniTest.expect.equality(vim.fn.readfile(fake.stdin_file), { "from shell" })
end

return T
