--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local mark = config.mark
assert(mark ~= nil and mark ~= "", "Missing config: mark")

local chan = lib.connect(servername)
vim.rpcrequest(chan, "nvim_del_mark", mark)
vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)
