--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local config = lib.config()
local path = config.path
assert(path ~= nil and path ~= "", "Missing config: path")

vim.system({ "git", "restore", "--staged", "--worktree", "--", path }, { text = true }):wait()
vim.system({ "git", "clean", "-f", "--", path }, { text = true }):wait()
