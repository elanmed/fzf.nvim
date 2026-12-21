--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local delimiter = config.delimiter

local cwd = vim.uv.cwd()
assert(cwd ~= nil)

--- @class QuickfixScriptItem
--- @field bufnr integer
--- @field lnum integer
--- @field col integer
--- @field text string

--- @class QuickfixScriptList
--- @field items QuickfixScriptItem[]

local chan = lib.connect(servername)
--- @type QuickfixScriptList | nil
local qf_list = vim.rpcrequest(chan, "nvim_call_function", "getqflist", { { items = 0 } })
if qf_list == nil then
  vim.fn.chanclose(chan)
  pcall(vim.fn.serverstop, vim.v.servername)
  return
end

for _, entry in ipairs(qf_list.items) do
  if entry.bufnr == 0 then
    goto continue
  end

  --- @type string | nil
  local filename = vim.rpcrequest(chan, "nvim_buf_get_name", entry.bufnr)
  if filename == nil or filename == "" then
    goto continue
  end

  local rel_file = lib.relative_path(filename, cwd)
  lib.write_entry(
    { vim.nonnil(rel_file, filename), tostring(entry.lnum), tostring(entry.col), entry.text },
    delimiter
  )
  ::continue::
end

vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)
