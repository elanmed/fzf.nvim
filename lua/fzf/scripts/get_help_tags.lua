--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local delimiter = config.delimiter

local chan = lib.connect(servername)
--- @type string[] | nil
local tags_files = vim.rpcrequest(chan, "nvim_get_runtime_file", "doc/tags", true)
vim.fn.chanclose(chan)
if tags_files == nil then
  pcall(vim.fn.serverstop, vim.v.servername)
  return
end

for _, tags_file in ipairs(tags_files) do
  local doc_dir = vim.fs.dirname(tags_file)
  for _, line in ipairs(vim.fn.readfile(tags_file)) do
    local fields = vim.split(line, "\t", { plain = true })
    local tag = fields[1]
    local file = fields[2]
    if tag ~= nil and file ~= nil and not vim.startswith(tag, "!_TAG_") then
      lib.write_entry({ tag, vim.fs.joinpath(doc_dir, file) }, delimiter)
    end
  end
end

pcall(vim.fn.serverstop, vim.v.servername)
