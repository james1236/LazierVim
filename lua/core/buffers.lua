-- Quitting and closing buffers (keymaps.lua's <leader>q, <leader>x and <leader>Q), asking first about anything that
-- would be lost (unsaved.lua)
local M = {}

function M.quit()
  if require("core.unsaved").ask({ retry = M.quit }) then vim.cmd("qa!") end
end

-- The window shows the previous file, or another open one, or an empty buffer. With unsaved changes it asks first, and
-- on Cancel the file stays
function M.close()
  local buf = vim.api.nvim_get_current_buf()
  local terminal = vim.bo[buf].buftype == "terminal" -- Asks if something's running in it
  local asks = terminal or vim.bo[buf].modified and (vim.bo[buf].buftype == "" or vim.bo[buf].filetype == "oil")
  if asks and not require("core.unsaved").ask({ buf = buf, retry = M.close, doing = "Before closing" }) then return end
  local others = vim.tbl_filter(function(b) return b ~= buf and vim.bo[b].buflisted end, vim.api.nvim_list_bufs())
  local alt = vim.fn.bufnr("#")
  local next_buf = vim.tbl_contains(others, alt) and alt or others[1]
  if next_buf then vim.api.nvim_win_set_buf(0, next_buf) else vim.cmd("enew") end
  pcall(vim.api.nvim_command, (asks and "bdelete! " or "confirm bdelete ") .. buf)
  if vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buflisted then vim.api.nvim_win_set_buf(0, buf) end
end
-- :bd does the same, and so do :bw and :bun, which would otherwise ask in nvim's own way
vim.api.nvim_create_user_command("CloseBuffer", M.close, { desc = "Close buffer, asking about unsaved changes" })
for _, typed in ipairs({ "bd", "bdelete", "bw", "bwipeout", "bun", "bunload" }) do
  vim.keymap.set("ca", typed, function()
    local alone = vim.fn.getcmdtype() == ":" and vim.fn.getcmdline() == typed and vim.v.char == "\r"
    return alone and "CloseBuffer" or typed
  end, { expr = true })
end

-- Forgets this folder's session: closes every buffer (asking about unsaved ones) and goes back to the title screen
function M.forget_session()
  if not require("core.unsaved").ask({ retry = M.forget_session, doing = "Before closing everything" }) then return end
  vim.cmd("silent! tabonly | silent! only")
  require("core.session").delete()
  require("core.intro").show()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if buf ~= vim.api.nvim_get_current_buf() then pcall(vim.api.nvim_buf_delete, buf, { force = true }) end
  end
  vim.cmd("clearjumps")
end

return M
