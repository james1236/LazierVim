-- <leader>k (focus mode) shows the current buffer alone, 120 columns wide in the middle of the screen, over a
-- backdrop that also covers the statusline. It works as snacks.nvim's zen mode did in the LazyVim config: the
-- cursor line is centred when it opens, the window behind follows the cursor and any file opened, and going to another
-- split ends it (a popup like fzf's doesn't). <leader>k again, or closing it, ends it
local width = 120
local focus
local M = {}

-- The backdrop is the theme's darkest colour, or with transparency (<leader>ut) the terminal's background
local function backdrop_hl()
  local ok, colors = pcall(function() return require("base46").get_theme_tb("base_30") end)
  local bg = vim.g.transparent and "NONE" or (ok and colors.darker_black or "#000000")
  vim.api.nvim_set_hl(0, "FocusBackdrop", { bg = bg })
end
vim.api.nvim_create_autocmd("ColorScheme", { callback = backdrop_hl })

-- Ends it, back in the window it opened from
local function close()
  if not focus then return end
  local f = focus
  focus = nil
  if vim.api.nvim_get_current_win() == f.win and vim.api.nvim_win_is_valid(f.parent) then
    vim.api.nvim_set_current_win(f.parent)
  end
  -- It may close from another tab, as when <leader>z zooms it
  if vim.api.nvim_tabpage_is_valid(f.tab) then vim.t[f.tab].focus = nil end
  pcall(vim.api.nvim_del_augroup_by_id, f.group)
  for _, win in ipairs({ f.win, f.backdrop }) do
    if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end
  end
  vim.cmd.redrawstatus({ bang = true }) -- For its "zoomed"
end

-- The whole screen, so the statusline is hidden too
local function layout()
  local w, height = math.min(width, vim.o.columns), vim.o.lines - vim.o.cmdheight
  return { relative = "editor", row = 0, col = 0, width = vim.o.columns, height = height },
    { relative = "editor", row = 0, col = math.floor((vim.o.columns - w) / 2), width = w, height = height }
end

local function open()
  local parent, buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
  local view = vim.fn.winsaveview()
  backdrop_hl()
  local backdrop_box, win_box = layout()
  local backdrop = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), false,
    vim.tbl_extend("force", backdrop_box, { style = "minimal", focusable = false, zindex = 40, border = "none" }))
  vim.wo[backdrop].winhighlight = "Normal:FocusBackdrop"
  local win = vim.api.nvim_open_win(buf, true, vim.tbl_extend("force", win_box, { zindex = 41, border = "none" }))
  vim.wo[win].winhighlight = "NormalFloat:Normal"
  vim.w[win].shows_files = true -- For popups.lua
  vim.w[win].focus_mode = true -- popups.lua leaves it open
  vim.fn.winrestview(view)
  if vim.bo[buf].buftype ~= "terminal" then vim.cmd("normal! zz") end

  local group = vim.api.nvim_create_augroup("focus_mode", { clear = true })
  focus = { win = win, backdrop = backdrop, group = group, parent = parent,
    tab = vim.api.nvim_get_current_tabpage() }
  vim.t.focus = true
  local au = function(event, callback, opts)
    vim.api.nvim_create_autocmd(event, vim.tbl_extend("force", { group = group, callback = callback }, opts or {}))
  end
  au("WinClosed", close, { pattern = tostring(win) })
  au("CursorMoved", function()
    if vim.api.nvim_get_current_win() == win and vim.api.nvim_win_is_valid(parent) then
      vim.api.nvim_win_set_cursor(parent, vim.api.nvim_win_get_cursor(win))
    end
  end)
  au("BufWinEnter", function(ev)
    if vim.api.nvim_get_current_win() == win and vim.api.nvim_win_is_valid(parent) then
      vim.api.nvim_win_set_buf(parent, ev.buf)
    end
  end)
  au("WinEnter", function()
    local now = vim.api.nvim_get_current_win()
    if now ~= win and vim.api.nvim_win_get_config(now).relative == "" then vim.schedule(close) end
  end)
  au("VimResized", function()
    local b, w = layout()
    if vim.api.nvim_win_is_valid(backdrop) then vim.api.nvim_win_set_config(backdrop, b) end
    if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_set_config(win, w) end
  end)
end

-- Opens it, or ends it if it's open
function M.toggle()
  if focus then close() else open() end
end

M.close = close
return M
