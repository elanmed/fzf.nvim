--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local bufnr = config.bufnr
assert(bufnr ~= nil and bufnr ~= "", "Missing config: bufnr")

local chan = lib.connect(servername)
vim.rpcrequest(chan, "nvim_cmd", { cmd = "bdelete", args = { tostring(bufnr) } }, {})
vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)
