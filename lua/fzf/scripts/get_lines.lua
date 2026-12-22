--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  local delimiter = ctx.delimiter
  local bufnr = tonumber(ctx.config.bufnr)
  assert(bufnr ~= nil, "Missing config: bufnr")

  --- @type string[] | nil
  local lines = ctx.request("nvim_buf_get_lines", bufnr, 0, -1, false)
  if lines == nil then
    return
  end

  for idx, line in ipairs(lines) do
    lib.write_entry({ tostring(idx), line }, delimiter)
  end
end)
