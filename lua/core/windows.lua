-- Zooming a window (<leader>z), moving between windows and tmux panes (Ctrl+H/J/K/L), and the tab line
local M = {}

-- The window gets a tab of its own (vim.t.zoomed), closed again to unzoom
function M.zoom()
  if vim.t.zoomed then
    vim.cmd("tabclose")
  elseif #vim.api.nvim_tabpage_list_wins(0) > 1 then
    vim.cmd("tab split")
    vim.t.zoomed = true
  end
end

-- Moves to the tmux pane that way (key is h, j, k or l) with tmux's select-pane. A tmux config can define
-- navigate-left, navigate-down and so on (as command-alias) to move its own way instead, such as without wrapping round
function M.tmux(key)
  if not vim.env.TMUX then return end
  local dir = ({ h = "left", j = "down", k = "up", l = "right" })[key]
  vim.system({ "tmux", "navigate-" .. dir }, {}, function(result)
    if result.code ~= 0 then vim.system({ "tmux", "select-pane", "-" .. dir:sub(1, 1):upper() }) end
  end)
end

-- Moves to the nvim split that way, and at the edge to the tmux pane that way. A popup covers the splits, so from one
-- it goes straight to tmux's pane. While there are multicursors, Ctrl+L clears them instead, as it does without this
local mcursor_ns = vim.api.nvim_create_namespace("nvim.multicursor")
function M.go(key)
  if key == "l" and #vim.api.nvim_buf_get_extmarks(0, mcursor_ns, 0, -1, { limit = 1 }) > 0 then
    vim.api.nvim_buf_clear_namespace(0, mcursor_ns, 0, -1)
    return
  end
  local win = vim.api.nvim_get_current_win()
  if vim.env.TMUX and vim.api.nvim_win_get_config(win).relative ~= "" then return M.tmux(key) end
  vim.cmd.wincmd(key)
  if vim.api.nvim_get_current_win() == win then M.tmux(key) end
end

-- Search windows (fzf-lua) take keys in terminal mode, where fzf would otherwise get them (Ctrl+J/K move down and up
-- the list there, as Ctrl+N/P and the arrows also do)
vim.api.nvim_create_autocmd("FileType", { pattern = "fzf", callback = function(args)
  if not vim.env.TMUX then return end
  for _, key in ipairs({ "h", "j", "k", "l" }) do
    vim.keymap.set("t", "<C-" .. key .. ">", function() M.tmux(key) end, { buffer = args.buf })
  end
end })

-- nvim's own tab line, at the top while there's more than one tab. The zoom tab doesn't count, and it's hidden while
-- zoomed or in focus mode, as the statusline is. Scheduled, as both mark their tab after entering it
vim.api.nvim_create_autocmd({ "TabNew", "TabClosed", "TabEnter", "WinEnter" }, { callback = vim.schedule_wrap(function()
  local tabs = vim.tbl_filter(function(t) return not vim.t[t].zoomed end, vim.api.nvim_list_tabpages())
  local show = #tabs > 1 and not vim.t.zoomed and not vim.t.focus
  if vim.o.showtabline ~= (show and 2 or 0) then vim.o.showtabline = show and 2 or 0 end
end) })

return M
