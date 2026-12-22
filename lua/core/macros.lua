-- Macros record with Alt+q (keymaps.lua), always in register q
local M = {}

-- Starts recording, or stops it
function M.record() return vim.fn.reg_recording() == "" and "qq" or "q" end

-- @@ plays the last macro played. Playing each new one once while its register is empty makes it that macro
vim.api.nvim_create_autocmd("RecordingLeave", { callback = function()
  local reg = vim.v.event.regname:lower()
  vim.schedule(function()
    local macro = vim.fn.getreginfo(reg)
    vim.fn.setreg(reg, {})
    pcall(vim.api.nvim_command, "normal! @" .. reg)
    vim.fn.setreg(reg, macro)
  end)
end })

-- q is off (keymaps.lua) apart from q=. Where a plugin's window has a q of its own (to close it), it acts at once,
-- without waiting in case q= follows
vim.api.nvim_create_autocmd({ "BufEnter", "WinEnter" }, { callback = vim.schedule_wrap(function()
  local q = vim.fn.maparg("q", "n", false, true)
  if q.buffer ~= 1 or q.nowait == 1 then return end
  q.nowait = 1
  vim.fn.mapset("n", false, q)
end) })

return M
