local MiniTest = require "mini.test"
local new_set = MiniTest.new_set
local child = MiniTest.new_child_neovim()
local test_helpers = require "tests._helpers"
local equality = MiniTest.expect.equality

--- @class ScriptSourceSpec
--- @field script string
--- @field config? table<string, any>

--- @class OpenFixtureOpts
--- @field source? string|string[]|ScriptSourceSpec
--- @field options? string[]
--- @field delimiter? string
--- @field height? number
--- @field sink_mode "none"|"sink"|"sinklist"

--- @class OpenRecordingOpts
--- @field source? string|string[]|ScriptSourceSpec
--- @field options? string[]
--- @field delimiter? string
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

local fixture_bin = vim.fs.abspath "tests/fixtures/bin"
local fake_dir
local picker_invoked = false

--- @param name string
--- @return string
local function fake_file(name)
  return vim.fs.joinpath(fake_dir, name)
end

--- @param bin_dir string
--- @param state_dir string
local function use_fake_fzf(bin_dir, state_dir)
  vim.env.PATH = bin_dir .. ":" .. vim.env.PATH
  vim.env.FAKE_FZF_DIR = state_dir
end

local function release_fzf()
  vim.fn.writefile({}, fake_file "release")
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
local function open_picker_in_child(open_opts)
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
    delimiter = open_opts.delimiter,
    height = open_opts.height,
  }
  if open_opts.sink_mode == "sink" then
    opts.sink = sink
  elseif open_opts.sink_mode == "sinklist" then
    opts.sinklist = sinklist
  end

  require("fzf").open(opts)
end

--- @param open_opts OpenFixtureOpts
local function open_with_recording_sinks(open_opts)
  picker_invoked = true
  child.lua_func(open_picker_in_child, open_opts)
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

--- @class Workspace
--- @field root string
--- @field dir string
--- @field a_file string
--- @field b_file string
--- @field weird_file string
--- @field outside_file string
--- @field shop_file string
--- @field space_file string

--- @return Workspace
local function make_workspace()
  local root = vim.fn.tempname()
  local dir = vim.fs.joinpath(root, "work")
  local outside = vim.fs.joinpath(root, "outside")
  local workshop = vim.fs.joinpath(root, "workshop")
  vim.fs.mkdir(dir, { parents = true })
  vim.fs.mkdir(outside, { parents = true })
  vim.fs.mkdir(workshop, { parents = true })
  local workspace = {
    root = root,
    dir = dir,
    a_file = vim.fs.joinpath(dir, "a.txt"),
    b_file = vim.fs.joinpath(dir, "b.txt"),
    weird_file = vim.fs.joinpath(dir, "we|ird.txt"),
    outside_file = vim.fs.joinpath(outside, "c.txt"),
    shop_file = vim.fs.joinpath(workshop, "d.txt"),
    space_file = vim.fs.joinpath(dir, "sp ace.txt"),
  }
  vim.fn.writefile({ "a one", "a two", "a three" }, workspace.a_file)
  vim.fn.writefile({ "b one", "b two", "b three" }, workspace.b_file)
  vim.fn.writefile({ "weird one" }, workspace.weird_file)
  vim.fn.writefile({ "outside one" }, workspace.outside_file)
  vim.fn.writefile({ "workshop one" }, workspace.shop_file)
  vim.fn.writefile({ "space one", "space two" }, workspace.space_file)
  MiniTest.finally(function()
    vim.fs.rm(root, { recursive = true, force = true })
  end)
  child.lua_func(
    --- @param path string
    function(path)
      vim.cmd.cd(path)
    end,
    dir
  )

  return workspace
end

--- @param delimiter? string
--- @return string[]
local function git_status_args(delimiter)
  local value = vim.nonnil(delimiter, "|")
  return { "--delimiter=" .. value }
end

--- @param path string
--- @param mark string
--- @param lnum integer
local function set_child_mark(path, mark, lnum)
  child.lua_func(
    --- @param file string
    --- @param mark_name string
    --- @param line integer
    function(file, mark_name, line)
      vim.cmd.edit(vim.fn.fnameescape(file))
      vim.api.nvim_buf_set_mark(0, mark_name, line, 0, {})
    end,
    path,
    mark,
    lnum
  )
end

local function prefer_real_nvim()
  child.lua_func(function()
    vim.env.PATH = vim.fs.dirname(vim.v.progpath) .. ":" .. vim.env.PATH
  end)
end

--- @class PickerRun
--- @field source? string[]
--- @field chosen? string[]
--- @field opts? table<string, any>

--- @param picker string
--- @param run? PickerRun
local function run_picker(picker, run)
  picker_invoked = true
  run = vim.nonnil(run, {})
  if run.source ~= nil then
    vim.fn.writefile(run.source, fake_file "nvim_out")
  end
  if run.chosen ~= nil then
    vim.fn.writefile(run.chosen, fake_file "emit")
  end
  release_fzf()
  child.lua_func(function(name, opts)
    local fzf = require "fzf" --[[@as table<string, any>]]
    fzf[name](opts)
  end, picker, run.opts)
end

--- @param name string
--- @param expected string[]
--- @param filter? fun(line: string): boolean
local function expect_fake_file(name, expected, filter)
  test_helpers.expect_eventually(function()
    if vim.uv.fs_stat(fake_file(name)) == nil then
      return {}
    end
    local lines = vim.fn.readfile(fake_file(name))
    if filter == nil then
      return lines
    end
    return vim.tbl_filter(filter, lines)
  end, expected)
end

--- @param expected string[]
local function expect_fzf_stdin(expected)
  expect_fake_file("stdin", expected)
end

--- @param expected string[]
local function expect_fzf_stdin_unordered(expected)
  local sorted = vim.fn.sort(vim.deepcopy(expected))
  test_helpers.expect_eventually(function()
    if vim.uv.fs_stat(fake_file "stdin") == nil then
      return {}
    end
    return vim.fn.sort(vim.fn.readfile(fake_file "stdin"))
  end, sorted)
end

local replay_bind_prefix = "--bind=change:transform(printf %s {q} > "

--- @return string[] every argv item fzf received
local function raw_fzf_args()
  if vim.uv.fs_stat(fake_file "args") == nil then
    return {}
  end
  return vim.tbl_map(
    --- @param arg string
    --- @return string
    function(arg)
      return table.concat(vim.split(arg, "\\n", { plain = true }), "\n")
    end,
    vim.fn.readfile(fake_file "args")
  )
end

--- @param args string[]
--- @return string[] args without the replay bind, whose query file is a per-session tempname
local function without_replay_bind(args)
  return vim.tbl_filter(
    --- @param arg string
    function(arg)
      return not vim.startswith(arg, replay_bind_prefix)
    end,
    args
  )
end

--- @param expected string[]
local function expect_fzf_args(expected)
  test_helpers.expect_eventually(function()
    return without_replay_bind(raw_fzf_args())
  end, expected)
end

local function expect_no_picker()
  test_helpers.expect_eventually(function()
    return child.lua_func(float_window_config)
  end, false)
end

local T = new_set {
  hooks = {
    pre_case = function()
      child.restart { "-u", "scripts/minimal_init.lua" }
      child.o.lines = 50
      child.o.columns = 120
      child.lua_func(test_helpers.stub_notify)
      fake_dir = vim.fn.tempname()
      vim.fs.mkdir(fake_dir, { parents = true })
      child.lua_func(use_fake_fzf, fixture_bin, fake_dir)
      picker_invoked = false
    end,
    post_case = function()
      release_fzf()
      if picker_invoked then
        local ticks_without_args = 0
        vim.wait(1000, function()
          if vim.uv.fs_stat(fake_file "done") ~= nil then
            return true
          end
          if vim.uv.fs_stat(fake_file "args") ~= nil then
            return false
          end
          ticks_without_args = ticks_without_args + 1
          return ticks_without_args >= 10
        end, 10)
      end
      vim.fs.rm(fake_dir, { recursive = true, force = true })
    end,
    post_once = child.stop,
  },
}

T["open()"] = new_set()

T["open()"]["opens a bottom-anchored window at half the editor height with a terminal buffer"] = function()
  open_with_recording_sinks {
    source = { "alpha" },
    height = 0.5,
    sink_mode = "none",
  }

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
  open_with_recording_sinks {
    source = { "alpha" },
    height = 1,
    sink_mode = "none",
  }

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
  open_with_recording_sinks {
    source = { "alpha" },
    height = 0.5,
    sink_mode = "none",
  }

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
  open_with_recording_sinks {
    source = { "alpha" },
    height = 0.5,
    sink_mode = "none",
  }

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
  equality(child.lua_get "_G.open_events", { child.lua_func(float_window_ids) })
end

T["open()"]["ends above the command line when cmdheight is larger"] = function()
  child.o.cmdheight = 2
  open_with_recording_sinks {
    source = { "alpha" },
    height = 0.5,
    sink_mode = "none",
  }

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
  vim.fn.writefile({ "alpha", "beta" }, fake_file "emit")
  release_fzf()
  open_with_recording_sinks {
    source = { "alpha", "beta" },
    height = 0.5,
    sink_mode = "sink",
  }

  test_helpers.expect_eventually(function()
    return child.lua_get "_G.sink_calls"
  end, { "alpha" })
  equality(child.lua_get "_G.sinklist_calls", {})
  equality(test_helpers.get_calls(child, "notifications"), {})
  expect_fzf_args { "--delimiter=|" }
  expect_fzf_stdin { "alpha", "beta" }
  equality(child.lua_func(float_window_config), false)
end

T["open()"]["hands all chosen entries to sinklist"] = function()
  vim.fn.writefile({ "alpha", "beta" }, fake_file "emit")
  release_fzf()
  open_with_recording_sinks {
    source = { "alpha", "beta" },
    height = 0.5,
    sink_mode = "sinklist",
  }

  test_helpers.expect_eventually(function()
    return child.lua_get "_G.sinklist_calls"
  end, { { "alpha", "beta" } })
  equality(child.lua_get "_G.sink_calls", {})
end

T["open()"]["aborts silently when nothing is chosen"] = function()
  open_with_recording_sinks {
    source = { "alpha" },
    height = 0.5,
    sink_mode = "sinklist",
  }

  test_helpers.expect_eventually(function()
    return child.lua_func(float_window_config) ~= false
  end, true)
  release_fzf()
  test_helpers.expect_eventually(function()
    return child.lua_func(float_window_config)
  end, false)
  equality(child.lua_get "_G.sinklist_calls", {})
  equality(test_helpers.get_calls(child, "notifications"), {})
end

T["open()"]["warns and opens no window when fzf is missing"] = function()
  child.lua [[vim.env.PATH = "/nonexistent"]]
  open_with_recording_sinks {
    source = { "alpha" },
    height = 0.5,
    sink_mode = "sink",
  }

  test_helpers.expect_eventually(function()
    return test_helpers.get_calls(child, "notifications")
  end, {
    { name = "notify", args = { "[fzf-nvim]: fzf binary not found", vim.log.levels.WARN } },
  })
  equality(child.lua_func(float_window_config), false)
end

T["open()"]["passes caller options to fzf"] = function()
  vim.fn.writefile({ "alpha" }, fake_file "emit")
  release_fzf()
  open_with_recording_sinks {
    source = { "alpha" },
    options = { "--multi", "--bind='tab:select+up'" },
    height = 0.5,
    sink_mode = "sink",
  }

  test_helpers.expect_eventually(function()
    return child.lua_get "_G.sink_calls"
  end, { "alpha" })
  expect_fzf_args { "--delimiter=|", "--multi", "--bind=tab:select+up" }
end

T["open()"]["feeds a shell-command source to fzf"] = function()
  vim.fn.writefile({ "from shell" }, fake_file "emit")
  release_fzf()
  open_with_recording_sinks {
    source = "printf 'from shell\\n'",
    height = 0.5,
    sink_mode = "sink",
  }

  test_helpers.expect_eventually(function()
    return child.lua_get "_G.sink_calls"
  end, { "from shell" })
  expect_fzf_stdin { "from shell" }
end

T["parse_entry()"] = new_set()

T["parse_entry()"]["splits an entry by the delimiter into fields by index"] = function()
  equality(
    require("fzf").parse_entry("mark|12|src/init.lua", "|"),
    { "mark", "12", "src/init.lua" }
  )
end

T["parse_entry()"]["defaults the delimiter to a pipe"] = function()
  equality(require("fzf").parse_entry "a|b", { "a", "b" })
end

T["parse_entry()"]["splits with a per-call delimiter"] = function()
  equality(require("fzf").parse_entry("a;b;c", ";"), { "a", "b", "c" })
end

T["script()"] = new_set()

T["script()"]["returns the nvim -l command with escaped path, servername and config"] = function()
  local path = "/tmp/my script/run.lua"
  local expected = ([[nvim -l '/tmp/my script/run.lua' %s '{"delimiter":"|"}']]):format(
    vim.fn.shellescape(vim.v.servername)
  )
  equality(require("fzf").script(path), expected)
end

--- @param script_name string
--- @param expected_config table<string, any>
local function expect_script_command(script_name, expected_config)
  local path = vim.fs.joinpath(vim.fs.abspath ".", "lua", "fzf", "scripts", script_name .. ".lua")
  local command = require("fzf").script(script_name)
  local parts = vim.split(command, " ", { plain = true })
  equality(parts[1], "nvim")
  equality(parts[2], "-l")
  equality(parts[3], vim.fn.shellescape(path))
  equality(parts[4], vim.fn.shellescape(vim.v.servername))
  test_helpers.expect_json(parts[5]:sub(2, -2), expected_config)
end

T["script()"]["resolves a bundled script name with its default config"] = function()
  expect_script_command("delete_mark", { delimiter = "|", mark = "{1}" })
end

T["script()"]["defaults delete_buffer to field 1"] = function()
  expect_script_command("delete_buffer", { delimiter = "|", bufnr = "{1}" })
  expect_script_command("restore_git_file", { delimiter = "|", path = "{2}" })
end

T["script lib"] = new_set()

T["codec"] = new_set()

T["codec"]["collapses the delimiter and newlines to the escape placeholder"] = function()
  local codec = require("fzf").codec
  equality(codec.encode("a|b\nc", "|"), "a¬b¬c")
  equality(codec.encode("a;b\nc", ";"), "a¬b¬c")
  equality(codec.encode "plain", "plain")
end

T["codec"]["joins encoded fields with the delimiter"] = function()
  local codec = require("fzf").codec
  equality(codec.entry({ "we|ird", "two\nlines" }, "|"), "we¬ird|two¬lines")
  equality(codec.entry({ "a", "b" }, ";"), "a;b")
end

T["codec"]["reads an entry into named fields"] = function()
  local codec = require("fzf").codec
  equality(codec.read("a;b;c", { "path", "lnum" }, ";"), { path = "a", lnum = "b" })
  equality(codec.read("x|y", { "path", "lnum" }), { path = "x", lnum = "y" })
end

T["codec"]["splits an entry back into its fields"] = function()
  local codec = require("fzf").codec
  equality(codec.fields(codec.entry({ "a", "b;c" }, ";"), ";"), { "a", "b¬c" })
end

T["script lib"]["encodes entries through the shared codec in layout order"] = function()
  local codec = require("fzf").codec
  local lib = dofile(vim.fs.joinpath(vim.fs.abspath ".", "lua", "fzf", "scripts", "lib.lua"))
  equality(lib.default_delimiter, codec.delimiter)
  local ctx = { config = { fields = { "path", "text" } }, delimiter = "|" }
  equality(lib.entry(ctx, { text = "two\nlines", path = "we|ird" }), "we¬ird|two¬lines")
  equality(pcall(lib.entry, ctx, { path = "only" }), false)
  equality(pcall(lib.entry, ctx, { path = "a", text = "b", extra = "c" }), false)
end

T["script lib"]["keeps paths inside cwd relative and rejects outside prefixes"] = function()
  local lib = dofile(vim.fs.joinpath(vim.fs.abspath ".", "lua", "fzf", "scripts", "lib.lua"))
  equality(lib.relative_path("/tmp/work/a.txt", "/tmp/work"), "a.txt")
  equality(lib.relative_path("/tmp/workshop/a.txt", "/tmp/work"), nil)
  equality(lib.relative_path("/tmp/other/a.txt", "/tmp/work"), nil)
end

T["open()"]["feeds a bundled script source through plain nvim -l with servername and config"] = function()
  vim.fn.writefile({ "1|first", "2|second" }, fake_file "nvim_out")
  vim.fn.writefile({ "2|second" }, fake_file "emit")
  release_fzf()
  open_with_recording_sinks {
    source = { script = "get_lines", config = { bufnr = 42 } },
    height = 0.5,
    sink_mode = "sink",
  }

  test_helpers.expect_eventually(function()
    return child.lua_get "_G.sink_calls"
  end, { "2|second" })

  local nvim_args = vim.fn.readfile(fake_file "nvim_args")
  local expected_path =
    vim.fs.joinpath(vim.fs.abspath ".", "lua", "fzf", "scripts", "get_lines.lua")
  equality(#nvim_args, 4)
  equality(nvim_args[1], "-l")
  equality(nvim_args[2], expected_path)
  equality(vim.uv.fs_stat(nvim_args[2]) ~= nil, true)
  equality(nvim_args[3], child.lua_get "vim.v.servername")
  test_helpers.expect_json(
    nvim_args[4],
    { delimiter = "|", bufnr = 42, fields = { "lnum", "text" } }
  )
  expect_fzf_stdin { "1|first", "2|second" }
  expect_fzf_args { "--delimiter=|" }
end

T["open()"]["threads a per-call delimiter into the fzf flag and script config"] = function()
  vim.fn.writefile({ "1;first", "2;second" }, fake_file "nvim_out")
  vim.fn.writefile({ "1;first" }, fake_file "emit")
  release_fzf()
  open_with_recording_sinks {
    source = { script = "get_lines", config = { bufnr = 7 } },
    delimiter = ";",
    height = 0.5,
    sink_mode = "sink",
  }

  test_helpers.expect_eventually(function()
    return child.lua_get "_G.sink_calls"
  end, { "1;first" })

  local nvim_args = vim.fn.readfile(fake_file "nvim_args")
  test_helpers.expect_json(
    nvim_args[4],
    { delimiter = ";", bufnr = 7, fields = { "lnum", "text" } }
  )
  expect_fzf_args { "--delimiter=;" }
end

T["open()"]["errors and opens no window when a bundled script is missing"] = function()
  open_with_recording_sinks {
    source = { script = "no_such_script" },
    height = 0.5,
    sink_mode = "sink",
  }

  test_helpers.expect_eventually(function()
    return test_helpers.get_calls(child, "notifications")
  end, {
    {
      name = "notify",
      args = { "[fzf-nvim]: script not found: no_such_script", vim.log.levels.ERROR },
    },
  })
  equality(child.lua_func(float_window_config), false)
end

T["global_marks()"] = new_set()

T["global_marks()"]["lists only uppercase global marks inside the working directory as name, line and relative path"] = function()
  local workspace = make_workspace()
  set_child_mark(workspace.a_file, "A", 2)
  set_child_mark(workspace.b_file, "B", 3)
  set_child_mark(workspace.weird_file, "D", 1)
  set_child_mark(workspace.outside_file, "C", 1)
  set_child_mark(workspace.shop_file, "E", 1)
  set_child_mark(workspace.a_file, "a", 1)
  prefer_real_nvim()
  run_picker "global_marks"

  expect_fzf_stdin { "A|2|a.txt", "B|3|b.txt", "D|1|we¬ird.txt" }
  expect_no_picker()
end

T["global_marks()"]["jumps to the marked file and line on a single pick"] = function()
  local workspace = make_workspace()
  run_picker("global_marks", { source = { "A|2|sp ace.txt" }, chosen = { "A|2|sp ace.txt" } })

  test_helpers.expect_buffer(child, { name = workspace.space_file, cursor = { 2, 0 } })
  expect_fzf_args { "--delimiter=|" }
end

T["global_marks()"]["opens several picks in the quickfix list"] = function()
  make_workspace()
  local entries = { "A|2|a.txt", "B|3|b.txt" }
  run_picker("global_marks", { source = entries, chosen = entries })

  test_helpers.expect_quickfix(child, {
    items = {
      { filename = "a.txt", lnum = 2, col = 1 },
      { filename = "b.txt", lnum = 3, col = 1 },
    },
    quickfix_open = true,
  })
end

T["global_marks()"]["passes caller options through to fzf"] = function()
  local workspace = make_workspace()
  run_picker("global_marks", {
    source = { "A|2|a.txt" },
    chosen = { "A|2|a.txt" },
    opts = { options = { "--multi", "--preview='cat {3}'" } },
  })

  test_helpers.expect_buffer(child, { name = workspace.a_file })
  expect_fzf_args { "--delimiter=|", "--multi", "--preview=cat {3}" }
end

T["local_marks()"] = new_set()

T["local_marks()"]["lists the current buffer's lowercase marks as name and line"] = function()
  local workspace = make_workspace()
  set_child_mark(workspace.a_file, "a", 2)
  set_child_mark(workspace.a_file, "b", 3)
  set_child_mark(workspace.a_file, "A", 1)
  prefer_real_nvim()
  run_picker "local_marks"

  expect_fzf_stdin { "a|2", "b|3" }
  expect_fzf_args { "--delimiter=|" }
  expect_no_picker()
end

T["local_marks()"]["lists only the current buffer's marks"] = function()
  local workspace = make_workspace()
  set_child_mark(workspace.b_file, "b", 3)
  set_child_mark(workspace.a_file, "a", 2)
  prefer_real_nvim()
  run_picker "local_marks"

  expect_fzf_stdin { "a|2" }
  expect_no_picker()
end

T["local_marks()"]["jumps to the marked line on a single pick"] = function()
  local workspace = make_workspace()
  set_child_mark(workspace.a_file, "a", 3)
  run_picker("local_marks", { source = { "a|3" }, chosen = { "a|3" } })

  test_helpers.expect_buffer(child, { name = workspace.a_file, cursor = { 3, 0 } })
end

T["local_marks()"]["falls back to the first line when the entry has no line"] = function()
  local workspace = make_workspace()
  set_child_mark(workspace.a_file, "a", 3)
  run_picker("local_marks", { source = { "a" }, chosen = { "a" } })

  test_helpers.expect_buffer(child, { name = workspace.a_file, cursor = { 1, 0 } })
end

T["local_marks()"]["opens several picks in the quickfix list"] = function()
  local workspace = make_workspace()
  set_child_mark(workspace.a_file, "a", 2)
  run_picker("local_marks", {
    source = { "a|2", "b|3" },
    chosen = { "a|2", "b|3" },
  })

  test_helpers.expect_quickfix(child, {
    items = {
      { filename = "a.txt", lnum = 2, col = 1 },
      { filename = "a.txt", lnum = 3, col = 1 },
    },
    quickfix_open = true,
  })
end

T["local_marks()"]["passes caller options through to fzf"] = function()
  local workspace = make_workspace()
  set_child_mark(workspace.a_file, "a", 2)
  run_picker("local_marks", {
    source = { "a|2" },
    chosen = { "a|2" },
    opts = { options = { "--multi", "--preview='cat {2}'" } },
  })

  test_helpers.expect_buffer(child, { name = workspace.a_file, cursor = { 2, 0 } })
  expect_fzf_args { "--delimiter=|", "--multi", "--preview=cat {2}" }
end

T["buffers()"] = new_set()

T["buffers()"]["lists listed, loaded buffers inside the working directory as relative paths, skipping unnamed ones"] = function()
  local workspace = make_workspace()
  local bufnrs = child.lua_func(function(ws)
    local function open(file)
      vim.cmd.edit(vim.fn.fnameescape(file))
      return vim.api.nvim_get_current_buf()
    end
    local a = open(ws.a_file)
    local b = open(ws.b_file)
    open(ws.outside_file)
    open(ws.space_file)
    vim.bo[vim.api.nvim_get_current_buf()].buflisted = false
    vim.cmd.enew()
    local unloaded = vim.fn.bufadd(ws.weird_file)
    vim.bo[unloaded].buflisted = true
    return { a = a, b = b }
  end, workspace)
  prefer_real_nvim()
  run_picker "buffers"

  expect_fzf_stdin { ("%d|a.txt"):format(bufnrs.a), ("%d|b.txt"):format(bufnrs.b) }
  expect_no_picker()
end

T["buffers()"]["edits the file on a single pick"] = function()
  local workspace = make_workspace()
  run_picker("buffers", { source = { "1|a.txt" }, chosen = { "1|a.txt" } })

  test_helpers.expect_buffer(child, { name = workspace.a_file })
  expect_fzf_args { "--delimiter=|" }
end

T["buffers()"]["opens several picks in the quickfix list"] = function()
  make_workspace()
  local entries = { "1|a.txt", "2|b.txt" }
  run_picker("buffers", { source = entries, chosen = entries })

  test_helpers.expect_quickfix(child, {
    items = {
      { filename = "a.txt", lnum = 1, col = 1 },
      { filename = "b.txt", lnum = 1, col = 1 },
    },
    quickfix_open = true,
  })
end

T["buffers()"]["passes caller options through to fzf"] = function()
  local workspace = make_workspace()
  run_picker("buffers", {
    source = { "1|a.txt" },
    chosen = { "1|a.txt" },
    opts = { options = { "--multi", "--preview='cat {2}'" } },
  })

  test_helpers.expect_buffer(child, { name = workspace.a_file })
  expect_fzf_args { "--delimiter=|", "--multi", "--preview=cat {2}" }
end

T["registers()"] = new_set()

T["registers()"]["lists numbered registers with newlines shown as the placeholder"] = function()
  child.lua_func(function()
    for i = 1, 9 do
      vim.fn.setreg(tostring(i), ("r%d"):format(i))
    end
    vim.fn.setreg("1", "first\nsecond")
    vim.fn.setreg("2", "a|b")
  end)
  prefer_real_nvim()
  run_picker "registers"

  expect_fzf_stdin {
    "9|r9",
    "8|r8",
    "7|r7",
    "6|r6",
    "5|r5",
    "4|r4",
    "3|r3",
    "2|a¬b",
    "1|first¬second",
  }
  expect_no_picker()
end

T["registers()"]["sets the unnamed and clipboard registers to the chosen register's value"] = function()
  child.lua_func(function()
    vim.fn.setreg("1", "first\nsecond")
    vim.fn.setreg("", "old")
    vim.fn.setreg("+", "old")
  end)
  run_picker("registers", {
    source = { "1|first¬second" },
    chosen = { "1|first¬second" },
  })

  test_helpers.expect_eventually(function()
    return child.lua_func(function()
      return { unnamed = vim.fn.getreg "", clipboard = vim.fn.getreg "+" }
    end)
  end, { unnamed = "first\nsecond", clipboard = "first\nsecond" })
  expect_fzf_args { "--delimiter=|" }
end

T["registers()"]["passes caller options through to fzf"] = function()
  child.lua_func(function()
    vim.fn.setreg("1", "one")
  end)
  run_picker("registers", {
    source = { "1|one" },
    chosen = { "1|one" },
    opts = { options = { "--multi", "--preview='echo {2}'" } },
  })

  test_helpers.expect_eventually(function()
    return child.lua_func(function()
      return vim.fn.getreg ""
    end)
  end, "one")
  expect_fzf_args { "--delimiter=|", "--multi", "--preview=echo {2}" }
end

T["command_history()"] = new_set()

T["command_history()"]["lists the 15 most recent command-line history entries newest first through the script"] = function()
  child.lua_func(function()
    vim.fn.histdel "cmd"
    for i = 1, 17 do
      vim.fn.histadd("cmd", ("cmd-%d"):format(i))
    end
  end)
  prefer_real_nvim()
  run_picker "command_history"

  expect_fzf_stdin {
    "cmd-17",
    "cmd-16",
    "cmd-15",
    "cmd-14",
    "cmd-13",
    "cmd-12",
    "cmd-11",
    "cmd-10",
    "cmd-9",
    "cmd-8",
    "cmd-7",
    "cmd-6",
    "cmd-5",
    "cmd-4",
    "cmd-3",
  }
  expect_fzf_args { "--delimiter=|" }
  expect_no_picker()
end

T["command_history()"]["re-runs the chosen command on the command line"] = function()
  child.lua_func(function()
    vim.fn.histdel "cmd"
    vim.fn.histadd("cmd", "let g:command_history_picked = 'yes'")
    vim.g.command_history_picked = ""
  end)
  run_picker("command_history", {
    source = { "let g:command_history_picked = 'yes'" },
    chosen = { "let g:command_history_picked = 'yes'" },
  })

  test_helpers.expect_eventually(function()
    return child.lua_get "vim.g.command_history_picked"
  end, "yes")
  expect_fzf_args { "--delimiter=|" }
end

T["command_history()"]["passes caller options through to fzf"] = function()
  child.lua_func(function()
    vim.fn.histdel "cmd"
    vim.fn.histadd("cmd", "echo 1")
  end)
  run_picker("command_history", {
    source = { "echo 1" },
    chosen = { "echo 1" },
    opts = { options = { "--multi", "--preview='echo {1}'" } },
  })

  expect_fzf_stdin { "echo 1" }
  expect_fzf_args { "--delimiter=|", "--multi", "--preview=echo {1}" }
  local nvim_args = vim.fn.readfile(fake_file "nvim_args")
  test_helpers.expect_json(nvim_args[4], { delimiter = "|", limit = 15 })
end

--- @param items vim.quickfix.entry[]
local function set_quickfix(items)
  child.lua_func(function(entries)
    vim.fn.setqflist(entries)
  end, items)
end

T["quickfix_list()"] = new_set()

T["quickfix_list()"]["lists the quickfix entries as file, line, column and text through the script"] = function()
  local workspace = make_workspace()
  set_quickfix {
    { filename = workspace.a_file, lnum = 2, col = 3, text = "a two" },
    { filename = workspace.b_file, lnum = 3, col = 1, text = "b|three" },
  }
  prefer_real_nvim()
  run_picker "quickfix_list"

  expect_fzf_stdin { "a.txt|2|3|a two", "b.txt|3|1|b¬three" }
  expect_no_picker()
end

T["quickfix_list()"]["lists an entry outside the working directory by its absolute path"] = function()
  local workspace = make_workspace()
  set_quickfix {
    { filename = workspace.a_file, lnum = 2, col = 3, text = "a two" },
    { filename = workspace.outside_file, lnum = 1, col = 1, text = "outside one" },
  }
  prefer_real_nvim()
  run_picker "quickfix_list"

  expect_fzf_stdin { "a.txt|2|3|a two", workspace.outside_file .. "|1|1|outside one" }
  expect_no_picker()
end

T["quickfix_list()"]["skips entries with no file"] = function()
  local workspace = make_workspace()
  set_quickfix {
    { filename = workspace.a_file, lnum = 2, col = 3, text = "a two" },
    { pattern = "a two", text = "unfiled" },
  }
  prefer_real_nvim()
  run_picker "quickfix_list"

  expect_fzf_stdin { "a.txt|2|3|a two" }
  expect_no_picker()
end

T["quickfix_list()"]["falls back to the first line and column when an entry has no position"] = function()
  local workspace = make_workspace()
  child.lua_func(function(ws)
    vim.cmd.edit(vim.fn.fnameescape(ws.a_file))
    vim.api.nvim_win_set_cursor(0, { 3, 0 })
  end, workspace)
  run_picker("quickfix_list", {
    source = { "a.txt|0|0|a one" },
    chosen = { "a.txt|0|0|a one" },
  })

  test_helpers.expect_buffer(child, { name = workspace.a_file, cursor = { 1, 0 } })
end

T["quickfix_list()"]["jumps to the file and column on a single pick"] = function()
  local workspace = make_workspace()
  run_picker("quickfix_list", {
    source = { "a.txt|2|3|a two" },
    chosen = { "a.txt|2|3|a two" },
  })

  test_helpers.expect_buffer(child, { name = workspace.a_file, cursor = { 2, 2 } })
end

T["quickfix_list()"]["passes caller options through to fzf without default flags"] = function()
  local workspace = make_workspace()
  run_picker("quickfix_list", {
    source = { "a.txt|2|3|a two" },
    chosen = { "a.txt|2|3|a two" },
    opts = { options = { "--bind='tab:select+up'" } },
  })

  test_helpers.expect_buffer(child, { name = workspace.a_file, cursor = { 2, 2 } })
  expect_fzf_args { "--delimiter=|", "--bind=tab:select+up" }
end

T["quickfix_list()"]["opens several picks in the quickfix list"] = function()
  make_workspace()
  local entries = { "a.txt|2|3|a two", "b.txt|3|1|b three" }
  run_picker("quickfix_list", { source = entries, chosen = entries })

  test_helpers.expect_quickfix(child, {
    items = {
      { filename = "a.txt", lnum = 2, col = 3 },
      { filename = "b.txt", lnum = 3, col = 1 },
    },
    quickfix_open = true,
  })
end

T["quickfix_list()"]["closes the quickfix window and leaves the list intact"] = function()
  local workspace = make_workspace()
  set_quickfix { { filename = workspace.a_file, lnum = 1, col = 1, text = "a one" } }
  child.cmd "copen"
  run_picker("quickfix_list", {
    source = { "a.txt|2|3|a two" },
    chosen = { "a.txt|2|3|a two" },
  })

  test_helpers.expect_quickfix(child, {
    items = { { filename = "a.txt", lnum = 1, col = 1 } },
    quickfix_open = false,
  })
end

--- @class QuickfixStackFixture
--- @field title string
--- @field items vim.quickfix.entry[]

--- @param lists QuickfixStackFixture[]
local function set_quickfix_stack(lists)
  child.lua_func(
    --- @param entries_by_list QuickfixStackFixture[]
    function(entries_by_list)
      for _, list in ipairs(entries_by_list) do
        vim.fn.setqflist({}, " ", { items = list.items, title = list.title })
      end
    end,
    lists
  )
end

--- @type QuickfixStackFixture
local first_stack_list = {
  title = "first list",
  items = { { filename = "a.txt", lnum = 1, text = "first error" } },
}

T["quickfix_stack()"] = new_set()

T["quickfix_stack()"]["lists each list by number, title, size and first item through the script"] = function()
  set_quickfix_stack {
    first_stack_list,
    {
      title = "second list",
      items = {
        { filename = "b.txt", lnum = 2, text = "b|error" },
        { filename = "c.txt", lnum = 3, text = "second error" },
      },
    },
    { title = "empty list", items = {} },
  }
  prefer_real_nvim()
  run_picker "quickfix_stack"

  expect_fzf_stdin {
    "1|first list|1|first error",
    "2|second list|2|b¬error",
    "3|empty list|0|",
  }
  expect_no_picker()
end

T["quickfix_stack()"]["makes the picked list current and opens the quickfix window"] = function()
  set_quickfix_stack {
    first_stack_list,
    { title = "second list", items = { { filename = "b.txt", lnum = 2, text = "second error" } } },
  }
  run_picker("quickfix_stack", {
    source = { "1|first list|1|first error", "2|second list|1|second error" },
    chosen = { "1|first list|1|first error" },
  })

  test_helpers.expect_eventually(function()
    return child.lua_func(function()
      local quickfix_open = false
      for _, win in ipairs(vim.api.nvim_list_wins()) do
        if vim.bo[vim.api.nvim_win_get_buf(win)].buftype == "quickfix" then
          quickfix_open = true
        end
      end
      return {
        number = vim.fn.getqflist({ nr = 0 }).nr,
        first_item = vim.fn.getqflist()[1].text,
        quickfix_open = quickfix_open,
      }
    end)
  end, { number = 1, first_item = "first error", quickfix_open = true })
end

T["quickfix_stack()"]["passes caller options through to fzf"] = function()
  set_quickfix_stack { first_stack_list }
  run_picker("quickfix_stack", {
    source = { "1|first list|1|first error" },
    chosen = { "1|first list|1|first error" },
    opts = { options = { "--multi", "--preview='echo {2}'" } },
  })

  expect_fzf_args { "--delimiter=|", "--multi", "--preview=echo {2}" }
end

--- @param lines string[]
local function open_buffer_lines(lines)
  child.lua_func(function(buffer_lines)
    local bufnr = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_set_current_buf(bufnr)
    vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, buffer_lines)
  end, lines)
end

local buffer_lines_entries = { "1|alpha beta", "2|gamma delta" }

T["buffer_lines()"] = new_set()

T["buffer_lines()"]["lists the current buffer's lines as line number and text through the script"] = function()
  open_buffer_lines { "alpha beta", "gamma|delta" }
  prefer_real_nvim()
  run_picker "buffer_lines"

  expect_fzf_stdin { "1|alpha beta", "2|gamma¬delta" }
  expect_fzf_args { "--delimiter=|" }
  expect_no_picker()
end

T["buffer_lines()"]["moves the cursor to the start of the picked line on an empty query"] = function()
  open_buffer_lines { "alpha beta", "gamma delta", "third line" }
  run_picker("buffer_lines", {
    source = { "1|alpha beta", "3|third line" },
    chosen = { "", "3|third line" },
  })

  test_helpers.expect_buffer(child, { name = "", cursor = { 3, 0 } })
end

T["buffer_lines()"]["moves the cursor to the first fuzzy match of the query in the line"] = function()
  open_buffer_lines { "alpha beta", "gamma delta" }
  run_picker("buffer_lines", {
    source = buffer_lines_entries,
    chosen = { "dlta", "2|gamma delta" },
    opts = { options = { "--print-query" } },
  })

  test_helpers.expect_buffer(child, { name = "", cursor = { 2, 6 } })
end

T["buffer_lines()"]["finds the match column on a line containing the delimiter"] = function()
  open_buffer_lines { "gamma|delta" }
  run_picker("buffer_lines", {
    source = { "1|gamma¬delta" },
    chosen = { "dlta", "1|gamma¬delta" },
    opts = { options = { "--print-query" } },
  })

  test_helpers.expect_buffer(child, { name = "", cursor = { 1, 6 } })
end

T["buffer_lines()"]["converts the matched character position to a byte column"] = function()
  open_buffer_lines { "a€b gamma" }
  run_picker("buffer_lines", {
    source = { "1|a€b gamma" },
    chosen = { "gamma", "1|a€b gamma" },
    opts = { options = { "--print-query" } },
  })

  test_helpers.expect_buffer(child, { name = "", cursor = { 1, 6 } })
end

T["buffer_lines()"]["moves the cursor to the start of the line when the query matches nothing"] = function()
  open_buffer_lines { "alpha beta", "gamma delta" }
  run_picker("buffer_lines", {
    source = buffer_lines_entries,
    chosen = { "zzz", "2|gamma delta" },
    opts = { options = { "--print-query" } },
  })

  test_helpers.expect_buffer(child, { name = "", cursor = { 2, 0 } })
end

T["buffer_lines()"]["passes caller options through to fzf"] = function()
  open_buffer_lines { "alpha beta" }
  run_picker("buffer_lines", {
    source = { "1|alpha beta" },
    chosen = { "", "1|alpha beta" },
    opts = { options = { "--print-query", "--preview='echo {2}'" } },
  })

  test_helpers.expect_buffer(child, { name = "", cursor = { 1, 0 } })
  expect_fzf_args { "--delimiter=|", "--print-query", "--preview=echo {2}" }
end

T["buffer_lines()"]["leaves the cursor alone when only the query is printed"] = function()
  open_buffer_lines { "alpha beta", "gamma delta" }
  child.lua_func(function()
    vim.api.nvim_win_set_cursor(0, { 1, 2 })
  end)
  run_picker("buffer_lines", {
    source = buffer_lines_entries,
    chosen = { "dlta" },
    opts = { options = { "--print-query" } },
  })

  test_helpers.expect_buffer(child, { name = "", cursor = { 1, 2 } })
end

T["buffer_lines()"]["moves the cursor to the picked line when no query is printed"] = function()
  open_buffer_lines { "alpha beta", "gamma delta", "third line" }
  run_picker("buffer_lines", {
    source = { "1|alpha beta", "3|third line" },
    chosen = { "3|third line" },
  })

  test_helpers.expect_buffer(child, { name = "", cursor = { 3, 0 } })
end

--- @class GitWorkspace
--- @field dir string
--- @field modified_file string
--- @field untracked_file string

--- @param dir string
--- @param args string[]
local function git_in(dir, args)
  local result = vim
    .system(
      vim.list_extend({
        "git",
        "-c",
        "user.name=test",
        "-c",
        "user.email=test@example.com",
        "-c",
        "commit.gpgsign=false",
      }, args),
      { cwd = dir, text = true }
    )
    :wait()
  assert(result.code == 0, result.stderr)
end

--- @return string
local function make_git_dir()
  local dir = vim.fn.tempname()
  vim.fs.mkdir(dir, { parents = true })
  MiniTest.finally(function()
    vim.fs.rm(dir, { recursive = true, force = true })
  end)
  git_in(dir, { "init" })
  child.lua_func(
    --- @param path string
    function(path)
      vim.cmd.cd(path)
    end,
    dir
  )
  return dir
end

--- @return GitWorkspace
local function make_git_workspace()
  local dir = make_git_dir()
  --- @type GitWorkspace
  local workspace = {
    dir = dir,
    modified_file = vim.fs.joinpath(dir, "a.txt"),
    untracked_file = vim.fs.joinpath(dir, "new.txt"),
  }
  vim.fn.writefile({ "one", "two", "three" }, workspace.modified_file)
  git_in(dir, { "add", "a.txt" })
  git_in(dir, { "commit", "-m", "init" })
  vim.fn.writefile({ "one", "two changed", "three" }, workspace.modified_file)
  vim.fn.writefile({ "untracked" }, workspace.untracked_file)
  return workspace
end

--- @class FilesWorkspace
--- @field dir string
--- @field tracked_file string
--- @field untracked_file string
--- @field ignored_file string

--- @return FilesWorkspace
local function make_files_workspace()
  local dir = make_git_dir()
  --- @type FilesWorkspace
  local workspace = {
    dir = dir,
    tracked_file = vim.fs.joinpath(dir, "a.txt"),
    untracked_file = vim.fs.joinpath(dir, "new.txt"),
    ignored_file = vim.fs.joinpath(dir, "ignored.log"),
  }
  vim.fn.writefile({ "tracked" }, workspace.tracked_file)
  vim.fn.writefile({ "ignored.log" }, vim.fs.joinpath(dir, ".gitignore"))
  git_in(dir, { "add", "a.txt", ".gitignore" })
  git_in(dir, { "commit", "-m", "init" })
  vim.fn.writefile({ "untracked" }, workspace.untracked_file)
  vim.fn.writefile({ "ignored" }, workspace.ignored_file)
  return workspace
end

T["git_status()"] = new_set()

T["git_status()"]["lists git status entries as status and path through the script"] = function()
  make_git_workspace()
  prefer_real_nvim()
  run_picker "git_status"

  expect_fake_file("stdin", { " M|a.txt", "??|new.txt" })
  expect_fzf_args(git_status_args())
  expect_no_picker()
end

T["git_status()"]["edits the picked file at its first changed hunk"] = function()
  local workspace = make_git_workspace()
  run_picker("git_status", {
    source = { " M|a.txt", "??|new.txt" },
    chosen = { " M|a.txt" },
  })

  test_helpers.expect_buffer(child, { name = workspace.modified_file, cursor = { 2, 0 } })
end

T["git_status()"]["opens several picks in the quickfix list"] = function()
  make_git_workspace()
  run_picker("git_status", {
    source = { " M|a.txt", "??|new.txt" },
    chosen = { " M|a.txt", "??|new.txt" },
  })

  test_helpers.expect_quickfix(child, {
    items = {
      { filename = "a.txt", lnum = 1, col = 1 },
      { filename = "new.txt", lnum = 1, col = 1 },
    },
    quickfix_open = true,
  })
end

T["git_status()"]["lists the new path of a renamed file"] = function()
  local workspace = make_git_workspace()
  git_in(workspace.dir, { "mv", "a.txt", "b.txt" })
  prefer_real_nvim()
  run_picker "git_status"

  expect_fake_file("stdin", { "RM|b.txt", "??|new.txt" })
  expect_no_picker()
end

T["git_status()"]["threads a per-call delimiter into the script and the fzf flag"] = function()
  make_git_workspace()
  prefer_real_nvim()
  run_picker("git_status", { opts = { delimiter = ";" } })

  expect_fake_file("stdin", { " M;a.txt", "??;new.txt" })
  expect_fzf_args(git_status_args ";")
  expect_no_picker()
end

T["git_status()"]["passes caller options through to fzf"] = function()
  local workspace = make_git_workspace()
  run_picker("git_status", {
    source = { " M|a.txt", "??|new.txt" },
    chosen = { " M|a.txt" },
    opts = {
      options = {
        "--multi",
        "--with-nth={2}",
        "--preview=diff",
      },
    },
  })

  test_helpers.expect_buffer(child, { name = workspace.modified_file, cursor = { 2, 0 } })
  expect_fzf_args {
    "--delimiter=|",
    "--multi",
    "--with-nth={2}",
    "--preview=diff",
  }
end

T["git_status()"]["restore_git_file script restores a tracked file and removes an untracked one"] = function()
  local workspace = make_git_workspace()
  local script =
    vim.fs.joinpath(vim.fs.abspath ".", "lua", "fzf", "scripts", "restore_git_file.lua")

  --- @param path string
  local function run(path)
    local config = vim.json.encode { delimiter = "|", path = path }
    return vim
      .system({ vim.v.progpath, "-l", script, "unused", config }, { cwd = workspace.dir, text = true })
      :wait()
  end

  equality(run("a.txt").code, 0)
  equality(vim.fn.readfile(workspace.modified_file), { "one", "two", "three" })
  equality(vim.uv.fs_stat(workspace.untracked_file) ~= nil, true)

  equality(run("new.txt").code, 0)
  equality(vim.uv.fs_stat(workspace.untracked_file), nil)
end

--- @return string[] fzf args without the per-session replay bind
local function wait_for_fzf_args()
  test_helpers.expect_eventually(function()
    return #raw_fzf_args() > 0
  end, true)
  return without_replay_bind(raw_fzf_args())
end

--- @param args string[]
--- @param prefix string
--- @return string?
local function fzf_bind(args, prefix)
  for _, arg in ipairs(args) do
    if vim.startswith(arg, "--bind=" .. prefix) then
      return arg:sub(#"--bind=" + 1)
    end
  end
  return nil
end

--- @param bind string
--- @param marker string
--- @return string
local function action_command(bind, marker)
  local after = vim.nonnil(vim.split(bind, marker, { plain = true })[2], "")
  local close = after:find(")", 1, true)
  return after:sub(1, vim.nonnil(close, 1) - 1)
end

--- @param token string shell-ready path token from a bind
--- @return string
local function raw_path(token)
  if vim.startswith(token, "'") and vim.endswith(token, "'") then
    return token:sub(2, -2)
  end
  return token
end

--- @param args string[]
--- @return string, string ripgrep-mode and fzf-mode query files, taken from the ctrl-f bind
local function rg_swap_paths(args)
  local bind = vim.nonnil(fzf_bind(args, "ctrl-f:"), "")
  local command = action_command(bind, "transform-query(")
  local parts = vim.split(command, "echo {q} > ", { plain = true })
  local cat = vim.split(vim.nonnil(parts[2], ""), "; cat ", { plain = true })
  local fzf_path = vim.split(vim.nonnil(cat[2], ""), " 2>/dev/null", { plain = true })[1]
  return raw_path(vim.nonnil(cat[1], "")), raw_path(vim.nonnil(fzf_path, ""))
end

--- @param args string[]
--- @return string shell command fzf runs when the query changes
local function reload_command(args)
  local bind = vim.nonnil(fzf_bind(args, "change:reload("), "")
  return bind:sub(#"change:reload(sleep 0.05; " + 1, -2)
end

--- @param args string[]
--- @param query string
--- @param cwd string
--- @return string[] entries the reload command prints, sorted
local function reload_entries(args, query, cwd)
  local command = table.concat(
    vim.split(reload_command(args), "{q}", { plain = true }),
    vim.fn.shellescape(query)
  )
  local result = vim.system({ "sh", "-c", command }, { text = true, cwd = cwd }):wait()
  local lines = vim.split(vim.trim(result.stdout), "\n", { plain = true })
  if #lines == 1 and lines[1] == "" then
    return {}
  end
  return vim.fn.sort(lines)
end

--- @class RgArgsSpec
--- @field delimiter? string
--- @field query? string
--- @field bind_start? string
--- @field options? string[]

--- @param args string[]
--- @param spec? RgArgsSpec
local function expect_rg_args(args, spec)
  spec = vim.nonnil(spec, {})
  local delimiter = vim.nonnil(spec.delimiter, "|")
  --- @type string[]
  local expected = {
    "--delimiter=" .. delimiter,
    "--with-shell=/bin/sh -c",
    "--disabled",
    "--prompt=ripgrep> ",
  }
  if spec.query ~= nil then
    table.insert(expected, "--query=" .. spec.query)
  end
  for _, option in ipairs(vim.nonnil(spec.options, {})) do
    table.insert(expected, option)
  end
  --- @param arg string
  --- @return boolean
  local function is_bind(arg)
    return vim.startswith(arg, "--bind=")
  end
  equality(#vim.tbl_filter(is_bind, args), 4)
  equality(
    vim.tbl_filter(function(arg)
      return not is_bind(arg)
    end, args),
    expected
  )
  local start = "--bind=start:unbind(ctrl-r)"
  if spec.bind_start ~= nil then
    start = start .. "+" .. spec.bind_start
  end
  equality(vim.tbl_contains(args, start), true)
end

T["files()"] = new_set()

T["files()"]["lists tracked and untracked files, skipping ignored ones"] = function()
  make_files_workspace()
  prefer_real_nvim()
  run_picker "files"

  expect_fzf_stdin { ".gitignore", "a.txt", "new.txt" }
  expect_fzf_args { "--delimiter=|" }
  expect_no_picker()
end

T["files()"]["edits the picked file"] = function()
  local workspace = make_files_workspace()
  run_picker("files", {
    source = { ".gitignore", "a.txt", "new.txt" },
    chosen = { "a.txt" },
  })

  test_helpers.expect_buffer(child, { name = workspace.tracked_file, cursor = { 1, 0 } })
end

T["files()"]["opens several picks in the quickfix list"] = function()
  make_files_workspace()
  run_picker("files", {
    source = { ".gitignore", "a.txt", "new.txt" },
    chosen = { "a.txt", "new.txt" },
  })

  test_helpers.expect_quickfix(child, {
    items = {
      { filename = "a.txt", lnum = 1, col = 1 },
      { filename = "new.txt", lnum = 1, col = 1 },
    },
    quickfix_open = true,
  })
end

T["files()"]["threads a per-call delimiter into the fzf flag"] = function()
  make_files_workspace()
  prefer_real_nvim()
  run_picker("files", { opts = { delimiter = ";" } })

  expect_fzf_stdin { ".gitignore", "a.txt", "new.txt" }
  expect_fzf_args { "--delimiter=;" }
  expect_no_picker()
end

T["files()"]["passes caller options through to fzf"] = function()
  local workspace = make_files_workspace()
  run_picker("files", {
    source = { ".gitignore", "a.txt", "new.txt" },
    chosen = { "a.txt" },
    opts = {
      options = {
        "--multi",
        "--preview='bat {1}'",
      },
    },
  })

  expect_fzf_args {
    "--delimiter=|",
    "--multi",
    "--preview=bat {1}",
  }
  test_helpers.expect_buffer(child, { name = workspace.tracked_file, cursor = { 1, 0 } })
end

--- @class HelpWorkspace
--- @field dir string
--- @field help_file string

--- @return HelpWorkspace
local function make_help_workspace()
  local dir = vim.fn.tempname()
  vim.fs.mkdir(vim.fs.joinpath(dir, "doc"), { parents = true })
  MiniTest.finally(function()
    vim.fs.rm(dir, { recursive = true, force = true })
  end)

  --- @type HelpWorkspace
  local workspace = {
    dir = dir,
    help_file = vim.fs.joinpath(dir, "doc", "helper.txt"),
  }
  vim.fn.writefile({ "Help test entry", "", "Body of *test-tag* here." }, workspace.help_file)
  vim.fn.writefile(
    { "!_TAG_FILE_SORTED\t1\t//", "test-tag\thelper.txt\t/*test-tag*" },
    vim.fs.joinpath(dir, "doc", "tags")
  )
  child.lua_func(
    --- @param path string
    function(path)
      vim.opt.runtimepath:append(path)
    end,
    dir
  )

  return workspace
end

--- @param prefix string
--- @param expected string[]
local function expect_stdin_entries(prefix, expected)
  expect_fake_file(
    "stdin",
    expected,
    --- @param line string
    function(line)
      return vim.startswith(line, prefix)
    end
  )
end

T["help_tags()"] = new_set()

T["help_tags()"]["lists help tags with the file holding them"] = function()
  local workspace = make_help_workspace()
  prefer_real_nvim()
  run_picker "help_tags"

  expect_stdin_entries("test-tag|", { "test-tag|" .. workspace.help_file })
  expect_stdin_entries("!_TAG_", {})
  expect_fzf_args { "--delimiter=|" }
  expect_no_picker()
end

T["help_tags()"]["opens the chosen help entry at its tag"] = function()
  local workspace = make_help_workspace()
  run_picker("help_tags", {
    source = { "test-tag|" .. workspace.help_file },
    chosen = { "test-tag|" .. workspace.help_file },
  })

  test_helpers.expect_buffer(child, { name = workspace.help_file, cursor = { 3, 8 } })
  expect_fzf_args { "--delimiter=|" }
end

T["help_tags()"]["threads a per-call delimiter into the script and the fzf flag"] = function()
  local workspace = make_help_workspace()
  prefer_real_nvim()
  run_picker("help_tags", { opts = { delimiter = ";" } })

  expect_stdin_entries("test-tag;", { "test-tag;" .. workspace.help_file })
  expect_fzf_args { "--delimiter=;" }
  expect_no_picker()
end

--- @param lhs string
--- @param rhs string
--- @param desc string
local function set_child_keymap(lhs, rhs, desc)
  child.lua_func(
    --- @param left string
    --- @param right string
    --- @param description string
    function(left, right, description)
      vim.keymap.set("n", left, right, { desc = description })
    end,
    lhs,
    rhs,
    desc
  )
end

T["keymaps()"] = new_set()

T["keymaps()"]["lists mappings with mode, lhs, description and rhs"] = function()
  set_child_keymap("gx", ":echo 1<CR>", "demo mapping")
  child.lua_func(function()
    vim.keymap.set("n", "gy", ":echo 2<CR>")
    vim.cmd "map gz :echo 3<CR>"
  end)
  prefer_real_nvim()
  run_picker "keymaps"

  expect_stdin_entries("n|gx|", { "n|gx|demo mapping|:echo 1<CR>" })
  expect_stdin_entries("n|gy|", { "n|gy||:echo 2<CR>" })
  expect_stdin_entries("n|gz|", { "n|gz||:echo 3<CR>" })
  expect_fzf_args { "--delimiter=|" }
  expect_no_picker()
end

T["keymaps()"]["skips mappings defined by a Lua callback"] = function()
  set_child_keymap("gx", ":echo 1<CR>", "demo mapping")
  child.lua_func(function()
    vim.keymap.set("n", "gc", function() end, { desc = "callback mapping" })
  end)
  prefer_real_nvim()
  run_picker "keymaps"

  expect_stdin_entries("n|gx|", { "n|gx|demo mapping|:echo 1<CR>" })
  expect_stdin_entries("n|gc|", {})
end

T["keymaps()"]["puts the chosen mapping's command on the command line"] = function()
  run_picker("keymaps", {
    source = { "n|gx|demo mapping|:echo 1<CR>" },
    chosen = { "n|gx|demo mapping|:echo 1<CR>" },
  })

  test_helpers.expect_eventually(function()
    return child.lua_get "vim.fn.getcmdline()"
  end, "echo 1")
end

T["keymaps()"]["lists mappings of the requested mode"] = function()
  child.lua_func(function()
    vim.keymap.set("i", "jk", "<Esc>", { desc = "leave insert mode" })
  end)
  prefer_real_nvim()
  run_picker("keymaps", { opts = { mode = "i" } })

  expect_stdin_entries("i|jk|", { "i|jk|leave insert mode|<Esc>" })
  expect_no_picker()
end

T["keymaps()"]["lists visual mappings when asked for visual mode"] = function()
  child.lua_func(function()
    vim.keymap.set("v", "gs", ":echo 9<CR>", { desc = "visual map" })
  end)
  prefer_real_nvim()
  run_picker("keymaps", { opts = { mode = "V" } })

  expect_stdin_entries("v|gs|", { "v|gs|visual map|:echo 9<CR>" })
  expect_no_picker()
end

T["keymaps()"]["threads a per-call delimiter into the script and the fzf flag"] = function()
  set_child_keymap("gx", ":echo 1<CR>", "demo mapping")
  prefer_real_nvim()
  run_picker("keymaps", { opts = { delimiter = ";" } })

  expect_stdin_entries("n;gx;", { "n;gx;demo mapping;:echo 1<CR>" })
  expect_fzf_args { "--delimiter=;" }
  expect_no_picker()
end

T["colorschemes()"] = new_set()

T["colorschemes()"]["lists the colorschemes Neovim reports as available"] = function()
  prefer_real_nvim()
  run_picker "colorschemes"

  expect_stdin_entries("desert", { "desert" })
  expect_stdin_entries("habamax", { "habamax" })
  expect_fzf_args { "--delimiter=|" }
  expect_no_picker()
end

T["colorschemes()"]["applies the chosen colorscheme"] = function()
  run_picker("colorschemes", {
    source = { "blue", "desert" },
    chosen = { "desert" },
  })

  test_helpers.expect_eventually(function()
    return child.lua_get "vim.g.colors_name"
  end, "desert")
  expect_no_picker()
end

T["colorschemes()"]["applies the name in the first field of the chosen entry"] = function()
  run_picker("colorschemes", {
    source = { "desert|ignored" },
    chosen = { "desert|ignored" },
  })

  test_helpers.expect_eventually(function()
    return child.lua_get "vim.g.colors_name"
  end, "desert")
  expect_fzf_args { "--delimiter=|" }
end

T["colorschemes()"]["notifies when the chosen colorscheme fails to apply"] = function()
  run_picker("colorschemes", {
    source = { "not-a-colorscheme" },
    chosen = { "not-a-colorscheme" },
  })

  test_helpers.expect_eventually(function()
    return test_helpers.get_calls(child, "notifications")
  end, {
    {
      name = "notify",
      args = { "[fzf-nvim]: failed to apply colorscheme: not-a-colorscheme", vim.log.levels.ERROR },
    },
  })
end

--- @class SeedDiagnostic
--- @field lnum integer
--- @field col integer
--- @field severity integer
--- @field message string

--- @param file string
--- @param diagnostics SeedDiagnostic[]
local function seed_diagnostics(file, diagnostics)
  child.lua_func(
    --- @param path string
    --- @param items SeedDiagnostic[]
    function(path, items)
      vim.cmd.edit(vim.fn.fnameescape(path))
      vim.diagnostic.set(vim.api.nvim_create_namespace "fzf-nvim-test", 0, items)
    end,
    file,
    diagnostics
  )
end

--- @type SeedDiagnostic[]
local sample_diagnostics = {
  { lnum = 1, col = 4, severity = vim.diagnostic.severity.WARN, message = "second line warn" },
  { lnum = 2, col = 0, severity = vim.diagnostic.severity.ERROR, message = "third line error" },
}

T["diagnostics()"] = new_set()

T["diagnostics()"]["lists the current buffer's diagnostics"] = function()
  local workspace = make_workspace()
  seed_diagnostics(workspace.a_file, sample_diagnostics)
  prefer_real_nvim()
  run_picker "diagnostics"

  expect_fzf_stdin {
    "a.txt|2|5|WARN|second line warn",
    "a.txt|3|1|ERROR|third line error",
  }
  expect_fzf_args { "--delimiter=|" }
  expect_no_picker()
end

T["diagnostics()"]["lists only the current buffer's diagnostics"] = function()
  local workspace = make_workspace()
  seed_diagnostics(workspace.b_file, {
    { lnum = 0, col = 0, severity = vim.diagnostic.severity.ERROR, message = "b error" },
  })
  seed_diagnostics(workspace.a_file, {
    { lnum = 0, col = 0, severity = vim.diagnostic.severity.ERROR, message = "a error" },
  })
  prefer_real_nvim()
  run_picker "diagnostics"

  expect_fzf_stdin { "a.txt|1|1|ERROR|a error" }
  expect_no_picker()
end

T["diagnostics()"]["lists nothing when the buffer has no diagnostics"] = function()
  local workspace = make_workspace()
  child.lua_func(
    --- @param path string
    function(path)
      vim.cmd.edit(vim.fn.fnameescape(path))
    end,
    workspace.a_file
  )
  prefer_real_nvim()
  run_picker "diagnostics"

  expect_fzf_stdin {}
  expect_no_picker()
end

T["diagnostics()"]["jumps to the picked diagnostic"] = function()
  local workspace = make_workspace()
  run_picker("diagnostics", {
    source = { "a.txt|2|5|WARN|second line warn", "a.txt|3|1|ERROR|third line error" },
    chosen = { "a.txt|3|1|ERROR|third line error" },
  })

  test_helpers.expect_buffer(child, { name = workspace.a_file, cursor = { 3, 0 } })
end

T["diagnostics()"]["opens several picks in the quickfix list"] = function()
  make_workspace()
  run_picker("diagnostics", {
    source = { "a.txt|2|5|WARN|second line warn", "a.txt|3|1|ERROR|third line error" },
    chosen = { "a.txt|2|5|WARN|second line warn", "a.txt|3|1|ERROR|third line error" },
  })

  test_helpers.expect_quickfix(child, {
    items = {
      { filename = "a.txt", lnum = 2, col = 5 },
      { filename = "a.txt", lnum = 3, col = 1 },
    },
    quickfix_open = true,
  })
end

T["diagnostics()"]["threads a per-call delimiter into the script and the fzf flag"] = function()
  local workspace = make_workspace()
  seed_diagnostics(workspace.a_file, sample_diagnostics)
  prefer_real_nvim()
  run_picker("diagnostics", { opts = { delimiter = ";" } })

  expect_fzf_stdin {
    "a.txt;2;5;WARN;second line warn",
    "a.txt;3;1;ERROR;third line error",
  }
  expect_fzf_args { "--delimiter=;" }
  expect_no_picker()
end

--- @class OldfilesWorkspace
--- @field dir string
--- @field inside_file string
--- @field outside_file string

--- @return OldfilesWorkspace
local function make_oldfiles_workspace()
  local root = vim.fn.tempname()
  local dir = vim.fs.joinpath(root, "project")
  local outside = vim.fs.joinpath(root, "outside")
  vim.fs.mkdir(dir, { parents = true })
  vim.fs.mkdir(outside, { parents = true })
  MiniTest.finally(function()
    vim.fs.rm(root, { recursive = true, force = true })
  end)

  --- @type OldfilesWorkspace
  local workspace = {
    dir = dir,
    inside_file = vim.fs.joinpath(dir, "a.txt"),
    outside_file = vim.fs.joinpath(outside, "b.txt"),
  }
  vim.fn.writefile({ "inside" }, workspace.inside_file)
  vim.fn.writefile({ "second" }, vim.fs.joinpath(dir, "c.txt"))
  vim.fn.writefile({ "outside" }, workspace.outside_file)
  child.lua_func(
    --- @param path string
    function(path)
      vim.cmd.cd(path)
    end,
    dir
  )
  return workspace
end

T["oldfiles()"] = new_set()

T["oldfiles()"]["lists recent files relative to the working directory where possible"] = function()
  local workspace = make_oldfiles_workspace()
  child.lua_func(
    --- @param paths string[]
    function(paths)
      vim.v.oldfiles = paths
    end,
    { workspace.inside_file, workspace.outside_file }
  )
  prefer_real_nvim()
  run_picker "oldfiles"

  expect_fzf_stdin { "a.txt", workspace.outside_file }
  expect_fzf_args { "--delimiter=|" }
  expect_no_picker()
end

T["oldfiles()"]["edits the picked file"] = function()
  local workspace = make_oldfiles_workspace()
  run_picker("oldfiles", {
    source = { "a.txt", workspace.outside_file },
    chosen = { "a.txt" },
  })

  test_helpers.expect_buffer(child, { name = workspace.inside_file, cursor = { 1, 0 } })
end

T["oldfiles()"]["opens several picks in the quickfix list"] = function()
  make_oldfiles_workspace()
  run_picker("oldfiles", {
    source = { "a.txt", "c.txt" },
    chosen = { "a.txt", "c.txt" },
  })

  test_helpers.expect_quickfix(child, {
    items = {
      { filename = "a.txt", lnum = 1, col = 1 },
      { filename = "c.txt", lnum = 1, col = 1 },
    },
    quickfix_open = true,
  })
end

T["oldfiles()"]["threads a per-call delimiter into the script and the fzf flag"] = function()
  local workspace = make_oldfiles_workspace()
  child.lua_func(
    --- @param paths string[]
    function(paths)
      vim.v.oldfiles = paths
    end,
    { workspace.inside_file, workspace.outside_file }
  )
  prefer_real_nvim()
  run_picker("oldfiles", { opts = { delimiter = ";" } })

  expect_fzf_stdin { "a.txt", workspace.outside_file }
  expect_fzf_args { "--delimiter=;" }
  expect_no_picker()
end

T["search_history()"] = new_set()

T["search_history()"]["lists the 15 most recent search patterns newest first"] = function()
  child.lua_func(function()
    vim.fn.histdel "/"
    for i = 1, 17 do
      vim.fn.histadd("/", ("search-%d"):format(i))
    end
  end)
  prefer_real_nvim()
  run_picker "search_history"

  expect_fzf_stdin {
    "search-17",
    "search-16",
    "search-15",
    "search-14",
    "search-13",
    "search-12",
    "search-11",
    "search-10",
    "search-9",
    "search-8",
    "search-7",
    "search-6",
    "search-5",
    "search-4",
    "search-3",
  }
  expect_fzf_args { "--delimiter=|" }
  expect_no_picker()
end

T["search_history()"]["leaves the chosen pattern on the search line"] = function()
  run_picker("search_history", {
    source = { "second", "first" },
    chosen = { "second" },
  })

  test_helpers.expect_eventually(function()
    return child.lua_get [[vim.fn.getcmdtype() .. "|" .. vim.fn.getcmdline()]]
  end, "/|second")
end

T["rg()"] = new_set()

T["rg()"]["lists ripgrep matches as path, line, column and text"] = function()
  make_workspace()
  prefer_real_nvim()
  run_picker("rg", { opts = { query = "one" } })
  local args = wait_for_fzf_args()

  expect_fzf_stdin_unordered {
    "a.txt|1|3|a one",
    "b.txt|1|3|b one",
    "sp ace.txt|1|7|space one",
    "we¬ird.txt|1|7|weird one",
  }
  expect_rg_args(args, { query = "one" })
end

T["rg()"]["encodes the delimiter in match paths and text"] = function()
  local workspace = make_workspace()
  vim.fn.writefile({ "a | one" }, vim.fs.joinpath(workspace.dir, "e.txt"))
  prefer_real_nvim()
  run_picker("rg", { opts = { query = "one" } })
  local args = wait_for_fzf_args()

  expect_fzf_stdin_unordered {
    "a.txt|1|3|a one",
    "b.txt|1|3|b one",
    "e.txt|1|5|a ¬ one",
    "sp ace.txt|1|7|space one",
    "we¬ird.txt|1|7|weird one",
  }
  expect_rg_args(args, { query = "one" })
end

T["rg()"]["evaluates flags typed in the query before the -- separator"] = function()
  make_workspace()
  prefer_real_nvim()
  run_picker("rg", { opts = { query = "-i -- ONE" } })

  expect_fzf_stdin_unordered {
    "a.txt|1|3|a one",
    "b.txt|1|3|b one",
    "sp ace.txt|1|7|space one",
    "we¬ird.txt|1|7|weird one",
  }
end

T["rg()"]["is case-sensitive and skips hidden files without caller flags"] = function()
  local workspace = make_workspace()
  vim.fn.writefile({ "hidden one" }, vim.fs.joinpath(workspace.dir, ".hidden.txt"))
  vim.fs.mkdir(vim.fs.joinpath(workspace.dir, ".git"), { parents = true })
  vim.fn.writefile({ "git one" }, vim.fs.joinpath(workspace.dir, ".git", "config"))
  prefer_real_nvim()
  run_picker("rg", { opts = { query = "one" } })
  local args = wait_for_fzf_args()

  expect_fzf_stdin_unordered {
    "a.txt|1|3|a one",
    "b.txt|1|3|b one",
    "sp ace.txt|1|7|space one",
    "we¬ird.txt|1|7|weird one",
  }
  expect_rg_args(args, { query = "one" })
end

T["rg()"]["opens with an empty query box listing every match"] = function()
  make_workspace()
  prefer_real_nvim()
  run_picker "rg"
  local args = wait_for_fzf_args()

  expect_fzf_stdin_unordered {
    "a.txt|1|1|a one",
    "a.txt|2|1|a two",
    "a.txt|3|1|a three",
    "b.txt|1|1|b one",
    "b.txt|2|1|b two",
    "b.txt|3|1|b three",
    "sp ace.txt|1|1|space one",
    "sp ace.txt|2|1|space two",
    "we¬ird.txt|1|1|weird one",
  }
  expect_rg_args(args, {})
end

T["rg()"]["keeps typed flags in the query box and applies them on reload"] = function()
  local workspace = make_workspace()
  prefer_real_nvim()
  run_picker("rg", { opts = { query = "-i -- " } })
  local args = wait_for_fzf_args()

  expect_fzf_stdin_unordered {
    "a.txt|1|1|a one",
    "a.txt|2|1|a two",
    "a.txt|3|1|a three",
    "b.txt|1|1|b one",
    "b.txt|2|1|b two",
    "b.txt|3|1|b three",
    "sp ace.txt|1|1|space one",
    "sp ace.txt|2|1|space two",
    "we¬ird.txt|1|1|weird one",
  }
  expect_rg_args(args, { query = "-i -- " })
  equality(
    reload_entries(args, "-i -- ONE", workspace.dir),
    vim.fn.sort {
      "a.txt|1|3|a one",
      "b.txt|1|3|b one",
      "sp ace.txt|1|7|space one",
      "we¬ird.txt|1|7|weird one",
    }
  )
end

T["rg()"]["treats an uppercase query as case-sensitive unless flags say otherwise"] = function()
  make_workspace()
  prefer_real_nvim()
  run_picker("rg", { opts = { query = "ONE" } })
  local args = wait_for_fzf_args()

  expect_fzf_stdin_unordered {}
  expect_rg_args(args, { query = "ONE" })
end

T["rg()"]["places preset flags before the query"] = function()
  local workspace = make_workspace()
  prefer_real_nvim()
  run_picker("rg", { opts = { query = "ONE", flags = { "-i" } } })
  local args = wait_for_fzf_args()

  expect_fzf_stdin_unordered {
    "a.txt|1|3|a one",
    "b.txt|1|3|b one",
    "sp ace.txt|1|7|space one",
    "we¬ird.txt|1|7|weird one",
  }
  expect_rg_args(args, { query = "ONE" })
  equality(
    reload_entries(args, "ONE", workspace.dir),
    vim.fn.sort {
      "a.txt|1|3|a one",
      "b.txt|1|3|b one",
      "sp ace.txt|1|7|space one",
      "we¬ird.txt|1|7|weird one",
    }
  )
end

T["rg()"]["opens at full height"] = function()
  make_workspace()
  prefer_real_nvim()
  picker_invoked = true
  child.lua_func(function()
    require("fzf").rg {}
  end)

  test_helpers.expect_eventually(function()
    local config = child.lua_func(float_window_config)
    return config and config.height
  end, 49)
end

T["rg()"]["edits the picked match at its line and column"] = function()
  local workspace = make_workspace()
  run_picker("rg", {
    chosen = { "b.txt|2|3|b two" },
  })

  test_helpers.expect_buffer(child, { name = workspace.b_file, cursor = { 2, 2 } })
end

T["rg()"]["opens several picks in the quickfix list"] = function()
  make_workspace()
  run_picker("rg", {
    chosen = { "a.txt|1|3|a one", "b.txt|2|3|b two" },
  })

  test_helpers.expect_quickfix(child, {
    items = {
      { filename = "a.txt", lnum = 1, col = 3 },
      { filename = "b.txt", lnum = 2, col = 3 },
    },
    quickfix_open = true,
  })
end

T["rg()"]["passes preset flags, include and exclude patterns into the command"] = function()
  local workspace = make_workspace()
  prefer_real_nvim()
  run_picker("rg", {
    opts = {
      query = "one",
      flags = { "-S", "-F" },
      include = { "^[ab]" },
      exclude = { "^b" },
    },
  })
  local args = wait_for_fzf_args()

  expect_fzf_stdin_unordered { "a.txt|1|3|a one" }
  expect_rg_args(args, { query = "one" })
  equality(reload_entries(args, "one", workspace.dir), { "a.txt|1|3|a one" })
end

T["rg()"]["toggles between ripgrep and fzf modes with the query preserved"] = function()
  make_workspace()
  prefer_real_nvim()
  run_picker("rg", { opts = { query = "one" } })
  local args = wait_for_fzf_args()
  local rg_path, fzf_path = rg_swap_paths(args)
  assert(rg_path ~= "" and fzf_path ~= "", "no query swap paths")

  --- @param bind string
  --- @param query string
  --- @return string
  local function transform(bind, query)
    local command = table.concat(
      vim.split(action_command(bind, "transform-query("), "{q}", { plain = true }),
      vim.fn.shellescape(query)
    )
    local result = vim.system({ "sh", "-c", command }, { text = true }):wait()
    return vim.trim(result.stdout)
  end

  local to_fzf = vim.nonnil(fzf_bind(args, "ctrl-f:"), "")
  local to_rg = vim.nonnil(fzf_bind(args, "ctrl-r:"), "")
  equality(transform(to_fzf, "one"), "")
  equality(vim.fn.readfile(rg_path), { "one" })
  equality(transform(to_rg, ""), "one")
end

T["rg()"]["starts with an initial query and the start binding"] = function()
  make_workspace()
  prefer_real_nvim()
  run_picker("rg", { opts = { query = "one", bind_start = "backward-char" } })
  local args = wait_for_fzf_args()

  expect_rg_args(args, { query = "one", bind_start = "backward-char" })
  equality(fzf_bind(args, "start:"), "start:unbind(ctrl-r)+backward-char")
  expect_fzf_stdin_unordered {
    "a.txt|1|3|a one",
    "b.txt|1|3|b one",
    "sp ace.txt|1|7|space one",
    "we¬ird.txt|1|7|weird one",
  }
end

T["rg()"]["threads a per-call delimiter into the command, the fzf flag and the sinks"] = function()
  local workspace = make_workspace()
  run_picker("rg", {
    chosen = { "b.txt;2;3;b two" },
    opts = { delimiter = ";", query = "one" },
  })
  local args = wait_for_fzf_args()

  expect_rg_args(args, { delimiter = ";", query = "one" })
  equality(
    reload_entries(args, "one", workspace.dir),
    vim.fn.sort {
      "a.txt;1;3;a one",
      "b.txt;1;3;b one",
      "sp ace.txt;1;7;space one",
      "we|ird.txt;1;7;weird one",
    }
  )
  expect_fzf_stdin_unordered {
    "a.txt;1;3;a one",
    "b.txt;1;3;b one",
    "sp ace.txt;1;7;space one",
    "we|ird.txt;1;7;weird one",
  }
  test_helpers.expect_buffer(child, { name = workspace.b_file, cursor = { 2, 2 } })
end

T["rg()"]["passes caller options through to fzf"] = function()
  make_workspace()
  prefer_real_nvim()
  run_picker("rg", { opts = { options = { "--multi", "--preview='cat {1}'" } } })
  local args = wait_for_fzf_args()

  expect_rg_args(args, { options = { "--multi", "--preview=cat {1}" } })
end

T["rg()"]["warns and opens no window when rg is missing"] = function()
  child.lua [[vim.env.PATH = "/nonexistent"]]
  run_picker "rg"

  test_helpers.expect_eventually(function()
    return test_helpers.get_calls(child, "notifications")
  end, {
    { name = "notify", args = { "[fzf-nvim]: rg binary not found", vim.log.levels.WARN } },
  })
  expect_no_picker()
end

--- @param query string
local function record_query(query)
  local bind = fzf_bind(raw_fzf_args(), "change:")
  assert(bind ~= nil, "no query recording bind in fzf args")
  local command = table.concat(
    vim.split(action_command(vim.nonnil(bind, ""), "transform("), "{q}", { plain = true }),
    vim.fn.shellescape(query)
  )
  local result = vim.system({ "sh", "-c", command }, { text = true }):wait()
  equality(result.code, 0)
end

T["replay()"] = new_set()

T["replay()"]["reopens the last picker with the previous query"] = function()
  make_workspace()
  prefer_real_nvim()
  run_picker "global_marks"
  wait_for_fzf_args()
  record_query "needle"

  run_picker "replay"

  expect_fzf_args { "--delimiter=|", "--query=needle" }
end

T["replay()"]["replaces a preset query with the recorded one"] = function()
  make_workspace()
  prefer_real_nvim()
  run_picker("global_marks", { opts = { options = { "--query=preset" } } })
  wait_for_fzf_args()
  record_query "typed"

  run_picker "replay"

  expect_fzf_args { "--delimiter=|", "--query=typed" }
end

T["replay()"]["keeps a preset query when nothing was typed"] = function()
  make_workspace()
  prefer_real_nvim()
  run_picker("global_marks", { opts = { options = { "--query=preset" } } })
  wait_for_fzf_args()

  run_picker "replay"

  expect_fzf_args { "--delimiter=|", "--query=preset" }
end

T["replay()"]["reopens with an empty query when the last query was cleared"] = function()
  make_workspace()
  prefer_real_nvim()
  run_picker("global_marks", { opts = { options = { "--query=preset" } } })
  wait_for_fzf_args()
  record_query ""

  run_picker "replay"

  expect_fzf_args { "--delimiter=|", "--query=" }
end

T["replay()"]["keeps the height of the original"] = function()
  make_workspace()
  prefer_real_nvim()
  run_picker("global_marks", { opts = { height = 0.2 } })
  wait_for_fzf_args()
  vim.fn.delete(fake_file "release")
  picker_invoked = true
  child.lua_func(function()
    require("fzf").replay()
  end)

  test_helpers.expect_eventually(function()
    local config = child.lua_func(float_window_config)
    return config and config.height
  end, 9)
end

T["replay()"]["keeps the sink of the original"] = function()
  local workspace = make_workspace()
  set_child_mark(workspace.a_file, "A", 2)
  prefer_real_nvim()
  run_picker "global_marks"
  wait_for_fzf_args()

  run_picker("replay", { chosen = { "A|2|a.txt" } })

  test_helpers.expect_buffer(child, { name = workspace.a_file, cursor = { 2, 0 } })
end

T["replay()"]["warns and opens no window when there is nothing to replay"] = function()
  run_picker "replay"

  test_helpers.expect_eventually(function()
    return test_helpers.get_calls(child, "notifications")
  end, {
    {
      name = "notify",
      args = { "[fzf-nvim]: no previous picker to replay", vim.log.levels.WARN },
    },
  })
  expect_no_picker()
end

--- @class UiSelectRun
--- @field items string[]
--- @field prompt? string
--- @field uppercase? boolean
--- @field picker? table<string, any>
--- @field chosen? string[]

--- @class UiSelectChoice
--- @field item string
--- @field index integer?

--- @param run UiSelectRun
local function run_ui_select(run)
  picker_invoked = true
  if run.chosen ~= nil then
    vim.fn.writefile(run.chosen, fake_file "emit")
  end
  release_fzf()
  child.lua_func(function(config)
    _G.choices = {}
    --- @param item string
    --- @param index integer?
    local record = function(item, index)
      table.insert(_G.choices, { item = item == nil and "nil" or tostring(item), index = index })
    end
    local select = require("fzf").ui_select
    if config.picker ~= nil then
      select = require("fzf").ui_select_with(config.picker)
    end
    if config.prompt == nil and not config.uppercase then
      select(config.items, nil, record)
      return
    end
    --- @type vim.ui.select.Opts
    local opts = { prompt = config.prompt, kind = "ignored" }
    if config.uppercase then
      --- @param item string
      opts.format_item = function(item)
        return vim.fn.toupper(item)
      end
    end
    select(config.items, opts, record)
  end, { items = run.items, prompt = run.prompt, uppercase = run.uppercase, picker = run.picker })
end

--- @return UiSelectChoice[]
local function choices()
  return child.lua_get "_G.choices"
end

T["ui_select()"] = new_set()

T["ui_select()"]["lists formatted items with the prompt as the header"] = function()
  run_ui_select {
    items = { "alpha", "beta" },
    prompt = "Pick one",
    uppercase = true,
  }

  expect_fzf_stdin { "1|ALPHA", "2|BETA" }
  expect_fzf_args { "--delimiter=|", "--with-nth={2}", "--header=Pick one" }
end

T["ui_select()"]["defaults to the item itself and an empty header"] = function()
  run_ui_select { items = { "alpha", "beta" } }

  expect_fzf_stdin { "1|alpha", "2|beta" }
  expect_fzf_args { "--delimiter=|", "--with-nth={2}", "--header=" }
end

T["ui_select()"]["collapses newlines and the delimiter in formatted items"] = function()
  run_ui_select { items = { "a|b", "c\nd" } }

  expect_fzf_stdin { "1|a¬b", "2|c¬d" }
end

T["ui_select_with()"] = new_set()

T["ui_select_with()"]["passes picker options through to fzf"] = function()
  run_ui_select {
    items = { "alpha", "beta" },
    picker = { options = { "--cycle", "--prompt='pick> '" } },
  }

  expect_fzf_stdin { "1|alpha", "2|beta" }
  expect_fzf_args {
    "--delimiter=|",
    "--with-nth={2}",
    "--header=",
    "--cycle",
    "--prompt=pick> ",
  }
end

T["ui_select_with()"]["uses the picker height"] = function()
  picker_invoked = true
  release_fzf()
  child.lua_func(function()
    local select = require("fzf").ui_select_with { height = 0.25 }
    select({ "alpha", "beta" }, nil, function() end)
  end)

  test_helpers.expect_eventually(function()
    local config = child.lua_func(float_window_config)
    return config and config.height
  end, 12)
end

T["ui_select()"]["returns the chosen item and its index"] = function()
  run_ui_select {
    items = { "alpha", "beta" },
    chosen = { "2|beta" },
  }

  test_helpers.expect_eventually(function()
    return choices()
  end, { { item = "beta", index = 2 } })
end

T["ui_select()"]["calls back with nil on abort"] = function()
  run_ui_select { items = { "alpha", "beta" } }

  test_helpers.expect_eventually(function()
    return choices()
  end, { { item = "nil" } })
end

return T
