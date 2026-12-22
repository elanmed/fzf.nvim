--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local config = lib.config()
local delimiter = config.delimiter

local result = vim
  .system({ "git", "ls-files", "-z", "--cached", "--others", "--exclude-standard" }, { text = true })
  :wait()
if result.code ~= 0 then
  io.stderr:write(vim.nonnil(result.stderr, ""))
  return
end

local paths = {}
for _, path in ipairs(vim.split(result.stdout, "\0", { plain = true })) do
  if path ~= "" then
    table.insert(paths, path)
  end
end
table.sort(paths)
for _, path in ipairs(paths) do
  lib.write_entry({ path }, delimiter)
end

pcall(vim.fn.serverstop, vim.v.servername)
