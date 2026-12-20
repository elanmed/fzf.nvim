local M = {}

M.check = function()
  vim.health.start "fzf.nvim"

  for _, binary in ipairs { "fzf", "rg", "bat" } do
    if vim.fn.executable(binary) ~= 1 then
      vim.health.warn(("%s: not found"):format(binary))
    else
      local version_line = vim.fn.systemlist({ binary, "--version" })[1]
      vim.health.ok(("%s: %s"):format(binary, version_line))
    end
  end
end

return M
