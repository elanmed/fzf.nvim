--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  local result = vim
    .system({ "git", "status", "--short", "--untracked-files" }, { text = true })
    :wait()
  if result.code ~= 0 then
    io.stderr:write(vim.nonnil(result.stderr, ""))
    return
  end

  --- @param path string
  --- @return string
  local rename_target = function(path)
    local parts = vim.split(path, " -> ", { plain = true })
    return vim.nonnil(parts[#parts], path)
  end

  for _, line in ipairs(vim.split(result.stdout, "\n", { plain = true })) do
    if line ~= "" then
      lib.write_entry(ctx, { status = line:sub(1, 2), path = rename_target(line:sub(4)) })
    end
  end
end)
