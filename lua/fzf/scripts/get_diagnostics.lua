--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

lib.run(function(ctx)
  local delimiter = ctx.delimiter
  local bufnr = tonumber(ctx.config.bufnr)
  assert(bufnr ~= nil, "Missing config: bufnr")

  --- @class DiagnosticScriptEntry
  --- @field lnum? integer
  --- @field col? integer
  --- @field severity? integer
  --- @field message string

  --- @type string
  local filename = ctx.request("nvim_buf_get_name", bufnr)
  --- @type DiagnosticScriptEntry[]
  local diagnostics = ctx.request("nvim_exec_lua", "return vim.diagnostic.get(...)", { bufnr })
  if filename == "" then
    return
  end

  local cwd = vim.uv.cwd()
  assert(cwd ~= nil)

  local severity_names = { "ERROR", "WARN", "INFO", "HINT" }
  local file = vim.nonnil(lib.relative_path(filename, cwd), filename)
  for _, diagnostic in ipairs(diagnostics) do
    local severity = vim.nonnil(diagnostic.severity, 1)
    lib.write_entry({
      file,
      tostring(vim.nonnil(diagnostic.lnum, 0) + 1),
      tostring(vim.nonnil(diagnostic.col, 0) + 1),
      vim.nonnil(severity_names[severity], "ERROR"),
      diagnostic.message,
    }, delimiter)
  end
end)
