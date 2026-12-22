-- The floating terminal (\), and running this folder's command in it (<leader>r). To use another terminal, replace
-- require("core.run").terminal (lua/local can)
local folders = require("core.folders")
local map = vim.keymap.set
local M = {}

-- One terminal, which keeps running while it's hidden
-- insert is whether it was in terminal mode when last hidden, as it opens that way again (normal mode keeps where
-- it's scrolled to)
local term = { buf = nil, win = nil, job = nil, insert = true }

local function layout()
  local width, height = vim.o.columns - 8, vim.o.lines - 6
  return { relative = "editor", style = "minimal", width = width, height = height, border = "rounded",
    row = math.ceil((vim.o.lines - height) / 2) - 1, col = math.ceil((vim.o.columns - width) / 2) - 1 } -- With the border
end

local function is_open() return term.win and vim.api.nvim_win_is_valid(term.win) end

local function hide()
  if is_open() then vim.api.nvim_win_close(term.win, true) end
end

-- Inside it, \ hides it, Esc goes to normal mode, and Ctrl+\ or Alt+\ types a \
local function start(dir)
  term.buf = vim.api.nvim_create_buf(false, true)
  local function tmap(lhs, rhs, desc) map("t", lhs, rhs, { buffer = term.buf, desc = desc }) end
  tmap("\\", hide, "Hide terminal")
  tmap("<C-\\>", "\\", "Type \\")
  tmap("<M-\\>", "<C-\\><C-n>i\\", "Type \\")
  tmap("<Esc>", "<cmd>stopinsert<cr>", "Normal mode")
  -- It covers nvim's splits, so Ctrl+H/J/K/L go straight to tmux's panes in every mode, as at nvim's edge (core/windows.lua)
  for _, key in ipairs({ "h", "j", "k", "l" }) do
    map({ "t", "n", "x" }, "<C-" .. key .. ">", function() require("core.windows").tmux(key) end, { buffer = term.buf })
  end
  -- Out of terminal mode the cursor stops at the last line with text, not in the empty rows below the prompt
  vim.api.nvim_create_autocmd("CursorMoved", { buffer = term.buf, callback = function()
    local last = math.max(vim.fn.prevnonblank("$"), 1)
    if vim.fn.line(".") > last then vim.api.nvim_win_set_cursor(0, { last, 0 }) end
  end })
  vim.api.nvim_create_autocmd("WinLeave", { buffer = term.buf, callback = function()
    term.insert = vim.api.nvim_get_mode().mode == "t"
  end })
  vim.api.nvim_buf_call(term.buf, function()
    term.job = vim.fn.jobstart(vim.o.shell, { term = true, cwd = dir, on_exit = vim.schedule_wrap(function()
      hide()
      if term.buf and vim.api.nvim_buf_is_valid(term.buf) then vim.api.nvim_buf_delete(term.buf, { force = true }) end
      term.buf, term.job, term.insert = nil, nil, true
    end) })
  end)
end

local function show(insert)
  if not is_open() then
    term.win = vim.api.nvim_open_win(term.buf, true, layout())
    -- The editor's background rather than the darker one of popups
    vim.wo[term.win].winhighlight = "NormalFloat:Normal,FloatBorder:LineNr"
  else
    vim.api.nvim_set_current_win(term.win)
  end
  if insert or term.insert then vim.cmd.startinsert() end
end

vim.api.nvim_create_autocmd("VimResized", { callback = function()
  if is_open() then vim.api.nvim_win_set_config(term.win, layout()) end
end })

-- Shows the floating terminal, or hides it if it's showing. With cmd, it shows it, stops whatever runs there
-- (Ctrl+C) and then runs cmd. dir is nvim's folder, where a new terminal starts
function M.terminal(dir, cmd)
  local new = not term.job
  if new then start(dir) end
  if not cmd and is_open() and not new then return hide() end
  show(cmd ~= nil)
  if cmd then
    if not new then vim.fn.chansend(term.job, "\3") end
    vim.defer_fn(function() if term.job then vim.fn.chansend(term.job, cmd .. "\r") end end, new and 0 or 200)
  end
end

-- Called through M, as lua/local can replace M.terminal
function M.toggle() M.terminal(vim.fn.getcwd()) end

-- <leader>r runs this folder's command (folder-settings.json's "run") in the floating terminal, in the folder that
-- sets it, after Ctrl+C stops whatever runs there. With unsaved files it first asks about each one (unsaved.lua),
-- and runs whatever the answers. Without a command of the folder's, it runs M.default (lua/local can set one), or
-- else asks for one. <leader>R sets the folder's command
M.default = nil
local function run(cmd, dir)
  require("core.unsaved").ask({ before_run = true, doing = "Before running" })
  -- A subfolder runs its parent folder's command there. The floating terminal may already be open elsewhere
  if dir ~= vim.fn.getcwd() then cmd = "cd " .. vim.fn.shellescape(dir) .. " && " .. cmd end
  M.terminal(vim.fn.getcwd(), cmd)
end
function M.set_command()
  vim.ui.input({ prompt = "Set this folder's run command: ", default = folders.get(vim.fn.getcwd(), "run") or "" },
    function(cmd)
      if not cmd or cmd == "" then return end
      folders.set(vim.fn.getcwd(), "run", cmd)
      run(cmd, vim.fn.getcwd())
    end)
end
function M.run()
  local cmd, dir = folders.get(vim.fn.getcwd(), "run")
  if not cmd and M.default then cmd, dir = M.default, vim.fn.getcwd() end
  if cmd then run(cmd, dir) else M.set_command() end
end

return M
