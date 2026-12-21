--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local delimiter = config.delimiter or "|"

local chan = lib.connect(servername)
--- @class MarkListEntry
--- @field file string
--- @field mark string
--- @field pos [integer, integer, integer, integer]

--- @type MarkListEntry[] | nil
local mark_list = vim.rpcrequest(chan, "nvim_call_function", "getmarklist", {})
local cwd = vim.uv.cwd()
assert(cwd ~= nil)
vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)
if mark_list == nil then
  return
end

--- @param mark string
--- @return boolean
local function is_uppercase(mark)
  local byte = mark:byte(1)
  return byte ~= nil and byte >= 65 and byte <= 90
end

local normalized_cwd = vim.fs.normalize(cwd)
local cwd_prefix = normalized_cwd
if cwd_prefix:sub(-1) ~= "/" then
  cwd_prefix = cwd_prefix .. "/"
end

for _, mark_entry in ipairs(mark_list) do
  local name = mark_entry.mark:sub(2, 2)
  if not is_uppercase(name) then
    goto continue
  end

  local normalized = vim.fs.normalize(mark_entry.file)
  if not vim.startswith(normalized, cwd_prefix) then
    goto continue
  end

  local rel_file = vim.fs.relpath(cwd, mark_entry.file)
  if rel_file == nil then
    goto continue
  end

  lib.write_entry({ name, tostring(mark_entry.pos[2]), rel_file }, delimiter)
  ::continue::
end
