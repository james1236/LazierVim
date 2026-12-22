-- The old version (<leader>o) and blame (gb) open in a pane left of the file, one at a time (vim.t.git_pane). Closing
-- either window leaves just the file, and the pane closes when the file's window goes to another file
local M = {}

local function opened_pane(kind, pane, file)
  vim.t.git_pane = { kind = kind, win = pane, file = file }
  -- BufWinLeave is when the window goes to another file (it isn't for moving to another window)
  local buf = vim.api.nvim_win_get_buf(file)
  vim.api.nvim_create_autocmd("BufWinLeave", { buffer = buf, callback = function()
    if not vim.api.nvim_win_is_valid(pane) then return true end
    if vim.api.nvim_get_current_win() ~= file then return end
    vim.schedule(function()
      if vim.api.nvim_win_is_valid(pane) then vim.api.nvim_win_close(pane, true) end
    end)
    if kind ~= "diff" then return true end
    -- nvim saved the window's options for this file as it left, diff on among them, and puts them back if it returns
    vim.api.nvim_create_autocmd("BufWinEnter", { buffer = buf, callback = function()
      if not vim.api.nvim_win_is_valid(file) then return true end
      if vim.api.nvim_get_current_win() ~= file then return end
      if not vim.t.git_pane then vim.cmd("diffoff") end
      return true
    end })
    return true
  end })
  vim.api.nvim_create_autocmd("WinClosed", {
    pattern = { tostring(pane), tostring(file) },
    once = true,
    callback = function(args)
      vim.schedule(function()
        local left = tonumber(args.match) == pane and file or pane
        if not vim.api.nvim_win_is_valid(left) then return end
        local tab = vim.api.nvim_win_get_tabpage(left)
        vim.t[tab].git_pane = nil
        if vim.wo[left].diff then vim.api.nvim_win_call(left, vim.cmd.diffoff) end
        if left == file or not vim.api.nvim_buf_is_valid(args.buf) then return end
        for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do -- The file is open in a split too
          if vim.api.nvim_win_get_buf(win) == args.buf then return vim.api.nvim_win_close(pane, true) end
        end
        vim.wo[pane].winfixbuf, vim.wo[pane].winfixwidth = false, false
        vim.api.nvim_win_set_buf(pane, args.buf)
      end)
    end,
  })
end

-- A function that opens a pane, or closes it if it's open
local function pane_toggle(kind, open)
  return function()
    require("core.focus").close() -- The pane opens beside the file, which focus mode covers
    local pane = vim.t.git_pane
    if not pane then return open() end
    vim.api.nvim_set_current_win(pane.file)
    vim.api.nvim_win_close(pane.win, true)
    if pane.kind ~= kind then vim.schedule(open) end
  end
end

-- Git's staged version (the last commit's, if nothing is staged), read-only, as a diff
M.old_version = pane_toggle("diff", function()
  local path = vim.uv.fs_realpath(vim.api.nvim_buf_get_name(0))
  local name = path and vim.fs.basename(path)
  local old = path and vim.system({ "git", "show", ":./" .. name }, { cwd = vim.fs.dirname(path), text = true }):wait()
  if not old or old.code ~= 0 then return vim.notify("Git isn't tracking this file", vim.log.levels.WARN) end
  local lines = vim.split((old.stdout:gsub("\n$", "")), "\n")
  if vim.deep_equal(lines, vim.api.nvim_buf_get_lines(0, 0, -1, false)) then
    local staged = vim.system({ "git", "diff", "--cached", "--quiet", "--", name }, { cwd = vim.fs.dirname(path) }):wait().code == 1
    return vim.notify(staged and "No changes since you staged it" or "No changes")
  end

  local file, filetype = vim.api.nvim_get_current_win(), vim.bo.filetype
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(buf, ("git://%d/%s"):format(buf, name))
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].bufhidden, vim.bo[buf].filetype, vim.bo[buf].modifiable = "wipe", filetype, false
  local pane = vim.api.nvim_open_win(buf, false, { split = "left", win = file })
  for _, win in ipairs({ pane, file }) do vim.api.nvim_win_call(win, vim.cmd.diffthis) end
  opened_pane("diff", pane, file)
end)

M.blame = pane_toggle("blame", function()
  if not (vim.b.gitsigns_status_dict or {}).added then return vim.notify("Git isn't tracking this file", vim.log.levels.WARN) end
  local file, buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
  require("gitsigns").blame({}, function()
    if vim.bo.filetype ~= "gitsigns-blame" then return end
    local pane = vim.api.nvim_get_current_win()
    opened_pane("blame", pane, file)
    -- Gitsigns closes its pane while the file's window is still closing, which nvim stops with an error. This waits,
    -- and only closes it when the window goes to another file
    vim.api.nvim_clear_autocmds({ group = "GitsignsBlame", event = { "BufHidden", "QuitPre" }, buffer = buf })
    vim.api.nvim_create_autocmd("BufHidden", { buffer = buf, once = true, callback = vim.schedule_wrap(function()
      if vim.api.nvim_win_is_valid(file) and vim.api.nvim_win_is_valid(pane) then vim.api.nvim_win_close(pane, true) end
    end) })
  end)
end)

return M
