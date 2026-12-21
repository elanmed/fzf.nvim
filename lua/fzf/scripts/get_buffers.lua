--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local delimiter = config.delimiter or "|"

local cwd = vim.uv.cwd()
assert(cwd ~= nil)

local chan = lib.connect(servername)
--- @type integer[] | nil
local buf_list = vim.rpcrequest(chan, "nvim_list_bufs")
if buf_list == nil then
  vim.fn.chanclose(chan)
  pcall(vim.fn.serverstop, vim.v.servername)
  return
end

for _, bufnr in ipairs(buf_list) do
  --- @type string | nil
  local bufname = vim.rpcrequest(chan, "nvim_buf_get_name", bufnr)
  if bufname == nil or bufname == "" then
    goto continue
  end

  --- @type boolean | nil
  local is_loaded = vim.rpcrequest(chan, "nvim_buf_is_loaded", bufnr)
  if not is_loaded then
    goto continue
  end

  --- @type boolean | nil
  local listed = vim.rpcrequest(chan, "nvim_get_option_value", "buflisted", { buf = bufnr })
  if not listed then
    goto continue
  end

  local rel_path = lib.relative_path(bufname, cwd)
  if rel_path == nil then
    goto continue
  end

  lib.write_entry({ tostring(bufnr), rel_path }, delimiter)
  ::continue::
end

vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)
