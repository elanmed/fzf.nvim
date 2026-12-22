--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  for i = 9, 1, -1 do
    --- @type string | nil
    local reg = ctx.request("nvim_call_function", "getreg", { tostring(i) })
    if reg ~= nil then
      lib.write_entry(ctx, { index = tostring(i), value = reg })
    end
  end
end)
