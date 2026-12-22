-- The cursor is never hidden behind a popup (a floating window), and popups don't stack:
-- - A popup closes when the cursor moves to any other window, popup or not (focus mode's window aside), so opening
--   one popup from another (the cheat sheet from the cheat sheet, files from the cheat sheet) leaves one
-- - A file or folder opened inside a popup (- for oil in the cheat sheet) opens in the window behind it instead
-- - Any popup over the cursor in an ordinary window is closed, in case one is left behind some other way
-- - Popups of this config (the cheat sheet, marked with w:popup) close when any other window opens. fzf-lua opens its
--   own without the events above, so they also close when an fzf window gets its filetype
-- A window closed before a scheduled check runs counts as none
local function is_float(win)
  return vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_config(win).relative ~= ""
end

-- ui2's message and command line windows, nvim's own completion menu, and questions that wait for an answer
-- (w:question, unsaved.lua's about oil's changes) are popups that are meant to stay
local function keep(win)
  return vim.w[win].question
    or vim.tbl_contains({ "cmd", "msg", "pager", "dialog" }, vim.bo[vim.api.nvim_win_get_buf(win)].filetype)
end

local function close(win)
  if vim.api.nvim_win_is_valid(win) and not keep(win) then pcall(vim.api.nvim_win_close, win, false) end
end

vim.api.nvim_create_autocmd("WinLeave", {
  callback = function()
    local win = vim.api.nvim_get_current_win()
    if not is_float(win) or vim.w[win].focus_mode then return end -- focus.lua decides when focus mode ends
    vim.schedule(function()
      local now = vim.api.nvim_get_current_win()
      if now == win or not vim.api.nvim_win_is_valid(win) then return end
      -- A popup's own popup, placed against it, leaves it open
      local config = vim.api.nvim_win_get_config(now)
      if config.relative == "win" and config.win == win then return end
      close(win)
    end)
  end,
})

vim.api.nvim_create_autocmd("BufWinEnter", {
  callback = function(args)
    local win = vim.api.nvim_get_current_win()
    if not is_float(win) or vim.w[win].shows_files or vim.api.nvim_win_get_buf(win) ~= args.buf then return end
    local buf = args.buf
    if not (vim.bo[buf].buflisted or vim.bo[buf].filetype == "oil") then return end
    vim.schedule(function()
      if not vim.api.nvim_win_is_valid(win) or vim.api.nvim_win_get_buf(win) ~= buf then return end
      pcall(vim.api.nvim_win_close, win, true)
      if is_float(0) then return end
      vim.api.nvim_win_set_buf(0, buf)
    end)
  end,
})

local function close_over_cursor()
  local cur = vim.api.nvim_get_current_win()
  if is_float(cur) then return end
  local pos = vim.fn.screenpos(cur, vim.fn.line("."), vim.fn.col("."))
  if pos.row == 0 then return end
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if win ~= cur and is_float(win) and not keep(win) then
      local top, left = unpack(vim.api.nvim_win_get_position(win))
      -- One cell more each way for a border
      local bottom, right = top + vim.api.nvim_win_get_height(win) + 1, left + vim.api.nvim_win_get_width(win) + 1
      if pos.row >= top and pos.row <= bottom and pos.col >= left and pos.col <= right then close(win) end
    end
  end
end
vim.api.nvim_create_autocmd({ "WinEnter", "CursorMoved", "CursorMovedI" }, {
  callback = function() vim.schedule(close_over_cursor) end,
})

local function close_marked()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.w[win].popup and win ~= vim.api.nvim_get_current_win() then close(win) end
  end
end
vim.api.nvim_create_autocmd("WinNew", { callback = close_marked })
vim.api.nvim_create_autocmd("FileType", { pattern = "fzf", callback = function()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.w[win].popup then close(win) end
  end
end })
