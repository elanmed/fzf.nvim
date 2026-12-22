--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  --- @type string[]
  local names = ctx.request("nvim_call_function", "getcompletion", { "", "color" })
  for _, name in ipairs(names) do
    lib.write_entry({ name }, ctx.delimiter)
  end
end)
