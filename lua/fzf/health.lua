local M = {}

--- @async
--- @param binary string
--- @return boolean
local executable = function(binary)
  local dirs = vim.split(vim.nonnil(vim.env.PATH, ""), ":", { plain = true, trimempty = true })
  for _, dir in ipairs(dirs) do
    local access_err, accessible = vim.async.await(function(callback)
      vim.uv.fs_access(vim.fs.joinpath(dir, binary), vim.uv.constants.X_OK, callback)
    end)
    if access_err == nil and accessible then
      return true
    end
  end

  return false
end

--- @async
M.check = function()
  vim.health.start "fzf.nvim"

  for _, binary in ipairs { "fzf", "rg", "bat" } do
    local available = executable(binary)
    local version = ""
    if available then
      local result = vim.async.await(3, vim.system, { binary, "--version" }, { text = true }) --[[@as vim.SystemCompleted]]
      version = vim.nonnil(vim.split(vim.trim(result.stdout), "\n", { plain = true })[1], "")
    end
    vim.async.sleep(0)

    if available then
      vim.health.ok(("%s: %s"):format(binary, version))
    else
      vim.health.warn(("%s: not found"):format(binary))
    end
  end
end

return M
