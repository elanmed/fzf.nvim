--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local delimiter = config.delimiter

--- @class QuickfixStackItem
--- @field text string

--- @class QuickfixStackListInfo
--- @field nr integer
--- @field title string
--- @field size integer
--- @field items QuickfixStackItem[]

local chan = lib.connect(servername)
--- @type { nr: integer } | nil
local last = vim.rpcrequest(chan, "nvim_call_function", "getqflist", { { nr = "$" } })
if last == nil then
  vim.fn.chanclose(chan)
  pcall(vim.fn.serverstop, vim.v.servername)
  return
end

for i = 1, last.nr do
  --- @type QuickfixStackListInfo | nil
  local info = vim.rpcrequest(chan, "nvim_call_function", "getqflist", { { nr = i, all = true } })
  if info ~= nil then
    local first_text = ""
    if info.items[1] ~= nil then
      first_text = info.items[1].text
    end
    lib.write_entry({ tostring(info.nr), info.title, tostring(info.size), first_text }, delimiter)
  end
end

vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)
