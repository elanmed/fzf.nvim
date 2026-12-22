--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local delimiter = config.delimiter

local chan = lib.connect(servername)
--- @type string[]
local names = vim.rpcrequest(chan, "nvim_call_function", "getcompletion", { "", "color" })
vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)

for _, name in ipairs(names) do
  lib.write_entry({ name }, delimiter)
end
