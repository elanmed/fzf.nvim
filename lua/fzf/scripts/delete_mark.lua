--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  local mark = ctx.config.mark
  assert(mark ~= nil and mark ~= "", "Missing config: mark")
  ctx.request("nvim_del_mark", mark)
end)
