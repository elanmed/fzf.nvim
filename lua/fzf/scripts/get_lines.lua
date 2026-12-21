--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local delimiter = config.delimiter or "|"
local bufnr = tonumber(config.bufnr)
assert(bufnr ~= nil, "Missing config: bufnr")

local chan = lib.connect(servername)
--- @type string[] | nil
local lines = vim.rpcrequest(chan, "nvim_buf_get_lines", bufnr, 0, -1, false)
vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)
if lines == nil then
  return
end

for idx, line in ipairs(lines) do
  lib.write_entry({ tostring(idx), line }, delimiter)
end
