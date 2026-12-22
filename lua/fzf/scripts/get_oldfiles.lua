--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  local delimiter = ctx.delimiter
  --- @type string[] | nil
  local files = ctx.request("nvim_get_vvar", "oldfiles")
  if files == nil then
    return
  end

  local cwd = vim.uv.cwd()
  assert(cwd ~= nil)

  for _, file in ipairs(files) do
    local rel_file = lib.relative_path(file, cwd)
    lib.write_entry({ vim.nonnil(rel_file, file) }, delimiter)
  end
end)
