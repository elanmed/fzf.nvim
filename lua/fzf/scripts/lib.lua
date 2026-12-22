--- @class FzfScriptContext
--- @field config table<string, any> JSON config passed in the last argument
--- @field delimiter string entry delimiter from the config, defaulting to "|"
--- @field positional? string first argument after the servername, e.g. an rg query
--- @field request fun(method: string, ...: any): any RPC to the parent, connecting on first use

--- @class FzfEntryCodec
--- @field delimiter string default single-character entry delimiter
--- @field escape string internal placeholder standing in for the delimiter and newlines
--- @field encode fun(content: string, delimiter?: string): string
--- @field fields fun(entry: string, delimiter?: string): string[]
--- @field read fun(entry: string, fields: string[], delimiter?: string): table<string, string|nil>
--- @field entry fun(fields: string[], delimiter?: string): string

--- @class FzfScriptLib
--- @field codec FzfEntryCodec
--- @field connect fun(servername: string): integer
--- @field config fun(): table<string, any>
--- @field run fun(body: fun(ctx: FzfScriptContext))
--- @field entry fun(ctx: FzfScriptContext, values: table<string, string>): string
--- @field write_entry fun(ctx: FzfScriptContext, values: table<string, string>)
--- @field write_raw fun(content: string)
--- @field relative_path fun(file: string, cwd: string): string?
--- @field default_delimiter string

local M = {}

local ENTRY_DELIMITER = "|"
local ENTRY_ESCAPE = "¬"

--- @param content string
--- @param delimiter? string
--- @return string
local encode_field = function(content, delimiter)
  local collapsed = table.concat(vim.split(content, "\n", { plain = true }), ENTRY_ESCAPE)
  local separator = vim.nonnil(delimiter, ENTRY_DELIMITER)
  return table.concat(vim.split(collapsed, separator, { plain = true }), ENTRY_ESCAPE)
end

--- @param entry string
--- @param delimiter? string
--- @return string[]
local split_fields = function(entry, delimiter)
  return vim.split(entry, vim.nonnil(delimiter, ENTRY_DELIMITER), { plain = true })
end

--- @type FzfEntryCodec
local codec = {
  delimiter = ENTRY_DELIMITER,
  escape = ENTRY_ESCAPE,
  encode = encode_field,
  fields = split_fields,
  --- @param entry string
  --- @param fields string[]
  --- @param delimiter? string
  --- @return table<string, string|nil>
  read = function(entry, fields, delimiter)
    local values = split_fields(entry, delimiter)
    local named = {}
    for index, name in ipairs(fields) do
      named[name] = values[index]
    end
    return named
  end,
  --- @param fields string[]
  --- @param delimiter? string
  --- @return string
  entry = function(fields, delimiter)
    --- @param field string
    --- @return string
    local encoded = vim.tbl_map(function(field)
      return encode_field(field, delimiter)
    end, fields)
    return table.concat(encoded, vim.nonnil(delimiter, ENTRY_DELIMITER))
  end,
}

M.codec = codec
M.default_delimiter = codec.delimiter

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

--- @param ctx FzfScriptContext
--- @param values table<string, string>
--- @return string
M.entry = function(ctx, values)
  local names = ctx.config.fields --[[@as string[] ]]
  local fields = {}
  for _, name in ipairs(names) do
    local value = values[name]
    assert(value ~= nil, ("missing field: %s"):format(name))
    table.insert(fields, value)
  end
  for name in pairs(values) do
    assert(vim.tbl_contains(names, name), ("unknown field: %s"):format(name))
  end
  return codec.entry(fields, ctx.delimiter)
end

--- @param ctx FzfScriptContext
--- @param values table<string, string>
M.write_entry = function(ctx, values)
  io.write(M.entry(ctx, values) .. "\n")
end

--- @param content string
M.write_raw = function(content)
  io.write(content .. "\n")
end

return M
