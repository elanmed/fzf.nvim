--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  local limit = vim.nonnil(ctx.config.limit, 15)
  local count = ctx.request("nvim_call_function", "histnr", { "cmd" })
  for i = 1, math.min(count, limit) do
    --- @type string | nil
    local item = ctx.request("nvim_call_function", "histget", { "cmd", i * -1 })
    if item ~= nil and item ~= "" then
      -- Write raw: write_entry would replace delimiters with ¬ and corrupt the command.
      io.write(item .. "\n")
    end
  end
end)
