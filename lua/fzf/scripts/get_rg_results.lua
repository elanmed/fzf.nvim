--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  local delimiter = ctx.delimiter
  local config = ctx.config
  local query = vim.nonnil(ctx.positional, vim.nonnil(config.query, "-- ''"))

  --- @param patterns string[]?
  --- @return vim.regex?
  local compile = function(patterns)
    if patterns == nil or #patterns == 0 then
      return nil
    end
    return vim.regex(table.concat(patterns, [[\|]]))
  end

  --- @param regex vim.regex?
  --- @param entry string
  --- @return boolean
  local matches = function(regex, entry)
    if regex == nil then
      return false
    end
    return regex:match_str(entry) ~= nil
  end

  local include = compile(config.include)
  local exclude = compile(config.exclude)

  local args = {
    "rg",
    "--field-match-separator",
    delimiter,
    "--column",
    "--null",
    "--color=never",
  }
  vim.list_extend(args, vim.nonnil(config.flags, {}))
  local command = table.concat(vim.tbl_map(vim.fn.shellescape, args), " ") .. " " .. query
  local result = vim.system({ "/bin/sh", "-c", command }, { text = true }):wait()
  if result.code >= 2 then
    io.stderr:write(vim.nonnil(result.stderr, ""))
    return
  end

  local entries = {}
  for _, line in ipairs(vim.split(result.stdout, "\n", { plain = true, trimempty = true })) do
    local parts = vim.split(line, "\0", { plain = true })
    local fields = vim.split(vim.nonnil(parts[2], ""), delimiter, { plain = true })
    local entry = lib.entry(ctx, {
      path = vim.nonnil(parts[1], ""),
      lnum = vim.nonnil(fields[1], ""),
      col = vim.nonnil(fields[2], ""),
      text = table.concat(fields, delimiter, 3),
    })
    if (include == nil or matches(include, entry)) and not matches(exclude, entry) then
      table.insert(entries, entry)
    end
  end
  table.sort(entries)
  for _, entry in ipairs(entries) do
    lib.write_raw(entry)
  end
end)
