-- The system's clipboard when there's no tool for it, and node for nvm users
local M = {}

-- The Pi has no clipboard tool, so "* and "+ use OSC 52
local model = vim.fn.filereadable("/proc/device-tree/model") == 1 and table.concat(vim.fn.readfile("/proc/device-tree/model")) or ""
if model:find("Raspberry Pi") then
  local osc52 = require("vim.ui.clipboard.osc52")
  vim.g.clipboard = {
    name = "OSC 52",
    copy = { ["+"] = osc52.copy("+"), ["*"] = osc52.copy("*") },
    paste = { ["+"] = osc52.paste("+"), ["*"] = osc52.paste("*") },
  }
  vim.o.clipboard = "unnamed"
end

-- zsh's nvm plugin only puts node on PATH when nvim is started from zsh, and Copilot and some language servers
-- need it
if vim.fn.executable("node") == 0 then
  local bins = vim.fn.glob("~/.nvm/versions/node/*/bin", false, true)
  table.sort(bins, function(a, b) return vim.version.lt(a:match("v([%d.]+)"), b:match("v([%d.]+)")) end)
  if #bins > 0 then vim.env.PATH = bins[#bins] .. ":" .. vim.env.PATH end
end

-- Before the clipboard is used (<leader>y and <leader>p): when nvim finds no tool for it, such as wl-copy or xclip,
-- it goes through the terminal (OSC 52). That's only said once, as a terminal without OSC 52 ignores it silently
function M.clipboard()
  if vim.fn.has("clipboard") == 1 then return end
  vim.g.clipboard = "osc52"
  vim.g.loaded_clipboard_provider = nil
  vim.cmd.runtime("autoload/provider/clipboard.vim")
  vim.notify("No clipboard tool found, so using the terminal's clipboard (OSC 52)")
end

return M
