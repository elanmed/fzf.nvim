--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  local delimiter = ctx.delimiter
  local bufnr = tonumber(ctx.config.bufnr)
  assert(bufnr ~= nil, "Missing config: bufnr")

  --- @class LocalMarkEntry
  --- @field mark string
  --- @field pos integer[]

  --- @type LocalMarkEntry[] | nil
  local mark_list = ctx.request("nvim_call_function", "getmarklist", { bufnr })
  if mark_list == nil then
    return
  end

  --- @param mark string
  --- @return boolean
  local function is_lowercase(mark)
    return mark >= "a" and mark <= "z"
  end

  for _, mark_entry in ipairs(mark_list) do
    local name = mark_entry.mark:sub(2, 2)
    if is_lowercase(name) then
      lib.write_entry({ name, tostring(mark_entry.pos[2]) }, delimiter)
    end
  end
end)
