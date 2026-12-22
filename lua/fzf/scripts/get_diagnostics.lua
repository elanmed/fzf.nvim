--- @type FzfScriptLib
local lib = dofile(vim.fs.joinpath(vim.fs.dirname(arg[0]), "lib.lua"))

local servername = arg[1]
local config = lib.config()
local delimiter = config.delimiter
local bufnr = tonumber(config.bufnr)
assert(bufnr ~= nil, "Missing config: bufnr")

--- @class DiagnosticScriptEntry
--- @field lnum integer
--- @field col integer
--- @field severity? integer
--- @field message string

local chan = lib.connect(servername)
--- @type string | nil
local filename = vim.rpcrequest(chan, "nvim_buf_get_name", bufnr)
--- @type DiagnosticScriptEntry[] | nil
local diagnostics =
  vim.rpcrequest(chan, "nvim_exec_lua", "return vim.diagnostic.get(...)", { bufnr })
vim.fn.chanclose(chan)
pcall(vim.fn.serverstop, vim.v.servername)
if filename == nil or diagnostics == nil then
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
    tostring(diagnostic.lnum + 1),
    tostring(diagnostic.col + 1),
    vim.nonnil(severity_names[severity], "ERROR"),
    diagnostic.message,
  }, delimiter)
end
