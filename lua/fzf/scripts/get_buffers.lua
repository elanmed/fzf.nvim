--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  local delimiter = ctx.delimiter
  local cwd = vim.uv.cwd()
  assert(cwd ~= nil)

  --- @type integer[] | nil
  local buf_list = ctx.request "nvim_list_bufs"
  if buf_list == nil then
    return
  end

  for _, bufnr in ipairs(buf_list) do
    --- @type string | nil
    local bufname = ctx.request("nvim_buf_get_name", bufnr)
    if bufname == nil or bufname == "" then
      goto continue
    end

    --- @type boolean | nil
    local is_loaded = ctx.request("nvim_buf_is_loaded", bufnr)
    if not is_loaded then
      goto continue
    end

    --- @type boolean | nil
    local listed = ctx.request("nvim_get_option_value", "buflisted", { buf = bufnr })
    if not listed then
      goto continue
    end

    local rel_path = lib.relative_path(bufname, cwd)
    if rel_path == nil then
      goto continue
    end

    lib.write_entry({ tostring(bufnr), rel_path }, delimiter)
    ::continue::
  end
end)
