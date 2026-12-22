--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  local mode = vim.nonnil(ctx.config.mode, "n")

  --- @class KeymapScriptEntry
  --- @field mode string
  --- @field lhs string
  --- @field rhs? string
  --- @field desc? string

  --- @type KeymapScriptEntry[]
  local maps = ctx.request("nvim_get_keymap", mode)

  for _, map in ipairs(maps) do
    if map.rhs ~= nil then
      local entry_mode = vim.trim(map.mode)
      if entry_mode == "" then
        entry_mode = mode
      end
      lib.write_entry(ctx, {
        mode = entry_mode,
        lhs = map.lhs,
        desc = vim.nonnil(map.desc, ""),
        rhs = map.rhs,
      })
    end
  end
end)
