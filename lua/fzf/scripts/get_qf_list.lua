--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  local cwd = vim.uv.cwd()
  assert(cwd ~= nil)

  --- @class QuickfixScriptItem
  --- @field bufnr integer
  --- @field lnum integer
  --- @field col integer
  --- @field text string

  --- @class QuickfixScriptList
  --- @field items QuickfixScriptItem[]

  --- @type QuickfixScriptList | nil
  local qf_list = ctx.request("nvim_call_function", "getqflist", { { items = 0 } })
  if qf_list == nil then
    return
  end

  for _, entry in ipairs(qf_list.items) do
    if entry.bufnr == 0 then
      goto continue
    end

    --- @type string | nil
    local filename = ctx.request("nvim_buf_get_name", entry.bufnr)
    if filename == nil or filename == "" then
      goto continue
    end

    local rel_file = lib.relative_path(filename, cwd)
    lib.write_entry(ctx, {
      path = vim.nonnil(rel_file, filename),
      lnum = tostring(entry.lnum),
      col = tostring(entry.col),
      text = entry.text,
    })
    ::continue::
  end
end)
