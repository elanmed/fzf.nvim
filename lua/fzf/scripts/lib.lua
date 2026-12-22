--- @class FzfScriptContext
--- @field config table<string, any> JSON config passed in the last argument
--- @field delimiter string entry delimiter from the config, defaulting to "|"
--- @field positional? string first argument after the servername, e.g. an rg query
--- @field request fun(method: string, ...: any): any RPC to the parent, connecting on first use

--- @class FzfScriptLib
--- @field connect fun(servername: string): integer
--- @field config fun(): table<string, any>
--- @field run fun(body: fun(ctx: FzfScriptContext))
--- @field sanitize fun(content: string, delimiter: string): string
--- @field entry fun(fields: string[], delimiter: string): string
--- @field write_entry fun(fields: string[], delimiter: string)
--- @field relative_path fun(file: string, cwd: string): string?
--- @field default_delimiter string

local M = {}

M.default_delimiter = "|"

--- @param servername string
--- @return integer
M.connect = function(servername)
  assert(servername ~= nil and servername ~= "", "Missing arg1: servername")
  local chan = vim.fn.sockconnect("pipe", servername, { rpc = true })
  assert(chan ~= 0, "Could not connect to " .. servername)
  return chan
end

--- @return table<string, any>
M.config = function()
  local raw = arg[#arg]
  local decoded = vim.json.decode(raw)
  if type(decoded) ~= "table" then
    return { delimiter = M.default_delimiter }
  end
  decoded.delimiter = vim.nonnil(decoded.delimiter, M.default_delimiter)
  return decoded --[[@as table<string, any>]]
end

--- @param body fun(ctx: FzfScriptContext)
M.run = function(body)
  local chan = nil
  --- @param method string
  --- @param ... any
  --- @return any
  local request = function(method, ...)
    if chan == nil then
      chan = M.connect(arg[1])
    end
    return vim.rpcrequest(chan, method, ...)
  end

  local config = M.config()
  --- @type FzfScriptContext
  local ctx = {
    config = config,
    delimiter = config.delimiter,
    request = request,
  }
  if #arg > 2 then
    ctx.positional = arg[2]
  end

  local ok, err = pcall(body, ctx)
  if chan ~= nil then
    vim.fn.chanclose(chan)
  end
  pcall(vim.fn.serverstop, vim.v.servername)
  if not ok then
    error(err, 0)
  end
end

--- @param content string
--- @param delimiter string
--- @return string
M.sanitize = function(content, delimiter)
  local collapsed = table.concat(vim.split(content, "\n", { plain = true }), "¬")
  return table.concat(vim.split(collapsed, delimiter, { plain = true }), "¬")
end

--- @param file string
--- @param cwd string
--- @return string?
M.relative_path = function(file, cwd)
  local normalized = vim.fs.normalize(file)
  local normalized_cwd = vim.fs.normalize(cwd)
  local prefix = normalized_cwd
  if prefix:sub(-1) ~= "/" then
    prefix = prefix .. "/"
  end
  if not vim.startswith(normalized, prefix) then
    return nil
  end
  return vim.fs.relpath(cwd, file)
end

--- @param fields string[]
--- @param delimiter string
--- @return string
M.entry = function(fields, delimiter)
  local sanitized = vim.tbl_map(function(field)
    return M.sanitize(field, delimiter)
  end, fields)
  return table.concat(sanitized, delimiter)
end

--- @param fields string[]
--- @param delimiter string
M.write_entry = function(fields, delimiter)
  io.write(M.entry(fields, delimiter) .. "\n")
end

return M
