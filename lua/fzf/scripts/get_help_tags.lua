--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  local delimiter = ctx.delimiter
  --- @type string[]
  local tags_files = ctx.request("nvim_get_runtime_file", "doc/tags*", true)

  for _, tags_file in ipairs(tags_files) do
    local doc_dir = vim.fs.dirname(tags_file)
    for _, line in ipairs(vim.fn.readfile(tags_file)) do
      local fields = vim.split(line, "\t", { plain = true })
      local tag = fields[1]
      local file = fields[2]
      if tag ~= nil and file ~= nil and not vim.startswith(tag, "!_TAG_") then
        lib.write_entry({ tag, vim.fs.joinpath(doc_dir, file) }, delimiter)
      end
    end
  end
end)
