--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local delimiter = config.delimiter
local mode = vim.nonnil(config.mode, "n")

--- @class KeymapScriptEntry
--- @field mode string
--- @field lhs string
--- @field rhs? string
--- @field desc? string

local chan = lib.connect(servername)
--- @type KeymapScriptEntry[]
local maps = vim.rpcrequest(chan, "nvim_get_keymap", mode)
vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)

for _, map in ipairs(maps) do
  if map.rhs ~= nil then
    local entry_mode = vim.trim(map.mode)
    if entry_mode == "" then
      entry_mode = mode
    end
    lib.write_entry({ entry_mode, map.lhs, vim.nonnil(map.desc, ""), map.rhs }, delimiter)
  end
end
