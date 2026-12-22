-- The column left of the text (options.lua's statuscolumn): the line number, coloured by the line's worst diagnostic,
-- then one cell for the git change bar, or in a folder for its changes not applied (explorer.lua)
local M = {}

function M.draw()
  if not vim.wo[vim.g.statusline_winid].number then return "" end
  if vim.v.virtnum ~= 0 then return "%= " end
  local buf, git = vim.api.nvim_win_get_buf(vim.g.statusline_winid), " "
  local namespaces = vim.api.nvim_get_namespaces()
  for _, name in ipairs({ "gitsigns_signs_", "gitsigns_signs_staged", "oil_changes" }) do
    local marks = namespaces[name] and vim.api.nvim_buf_get_extmarks(buf, namespaces[name], { vim.v.lnum - 1, 0 },
      { vim.v.lnum - 1, -1 }, { details = true, limit = 1 }) or {}
    local sign = marks[1] and marks[1][4]
    if sign and sign.sign_text then
      git = "%#" .. sign.sign_hl_group .. "#" .. vim.fn.strcharpart(sign.sign_text, 0, 1) .. "%*"
      break
    end
  end
  return "%=%l" .. git
end

return M
