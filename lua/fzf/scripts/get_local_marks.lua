--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local delimiter = config.delimiter
local bufnr = tonumber(config.bufnr)
assert(bufnr ~= nil, "Missing config: bufnr")

--- @class LocalMarkEntry
--- @field mark string
--- @field pos integer[]

local chan = lib.connect(servername)
--- @type LocalMarkEntry[] | nil
local mark_list = vim.rpcrequest(chan, "nvim_call_function", "getmarklist", { bufnr })
vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)
if mark_list == nil then
  return
end

--- @param mark string
--- @return boolean
local function is_lowercase(mark)
  return mark >= "a" and mark <= "z"
end

for _, mark_entry in ipairs(mark_list) do
  local name = mark_entry.mark:sub(2, 2)
  if is_lowercase(name) then
    lib.write_entry({ name, tostring(mark_entry.pos[2]) }, delimiter)
  end
end
