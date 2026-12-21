--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local limit = vim.nonnil(config.limit, 15)

local chan = lib.connect(servername)
local count = vim.rpcrequest(chan, "nvim_call_function", "histnr", { "cmd" })
for i = 1, math.min(count, limit) do
  --- @type string | nil
  local item = vim.rpcrequest(chan, "nvim_call_function", "histget", { "cmd", i * -1 })
  if item ~= nil and item ~= "" then
    -- Write raw: write_entry would replace delimiters with ¬ and corrupt the command.
    io.write(item .. "\n")
  end
end
vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)
