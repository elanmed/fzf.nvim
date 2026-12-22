--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local delimiter = config.delimiter

local chan = lib.connect(servername)
--- @type string[] | nil
local files = vim.rpcrequest(chan, "nvim_get_vvar", "oldfiles")
vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)
if files == nil then
  return
end

local cwd = vim.uv.cwd()
assert(cwd ~= nil)

for _, file in ipairs(files) do
  local rel_file = lib.relative_path(file, cwd)
  lib.write_entry({ vim.nonnil(rel_file, file) }, delimiter)
end
