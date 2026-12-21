--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local delimiter = config.delimiter or "|"

local chan = lib.connect(servername)
for i = 9, 1, -1 do
  --- @type string | nil
  local reg = vim.rpcrequest(chan, "nvim_call_function", "getreg", { tostring(i) })
  if reg ~= nil then
    lib.write_entry({ tostring(i), reg }, delimiter)
  end
end
vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)
