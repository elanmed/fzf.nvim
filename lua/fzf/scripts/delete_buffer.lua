--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  local bufnr = ctx.config.bufnr
  assert(bufnr ~= nil and bufnr ~= "", "Missing config: bufnr")
  ctx.request("nvim_cmd", { cmd = "bdelete", args = { tostring(bufnr) } }, {})
end)
