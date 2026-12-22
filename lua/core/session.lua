-- Each folder's open files and splits are saved on quit and when nvim loses focus, and opened again when nvim starts
-- without a file, unless it was started with `--cmd 'let g:no_sessions=1'`. :SessionLoad opens them again by hand
local dir = vim.fn.stdpath("state") .. "/sessions/"

local function session_file(ext)
  return dir .. vim.fn.getcwd():gsub("[/\\:]", "%%") .. (ext or ".vim")
end

-- nvim keeps one jump list (Ctrl+O, Ctrl+I) for every folder. Each folder's jumps are kept in a ShaDa file beside its
-- session instead: this 'shada' writes and reads jumps and marks only, leaving out files in /tmp (deleted by then)
local function with_jumps_only(fn)
  local shada = vim.o.shada
  vim.o.shada = "'100,f0,<0,:0,/0,@0,h,r/tmp/"
  pcall(fn)
  vim.o.shada = shada
end

-- Started on a file (nvim README.md), the folder's session is neither opened nor saved over
if vim.fn.argc() > 0 then vim.g.no_sessions = true end

local function has_file()
  return vim.tbl_contains(vim.api.nvim_list_bufs(), function(b)
    return vim.bo[b].buflisted and vim.bo[b].buftype == "" and vim.api.nvim_buf_get_name(b) ~= ""
  end, { predicate = true })
end

local function save()
  vim.fn.mkdir(dir, "p")
  vim.cmd("mksession! " .. vim.fn.fnameescape(session_file()))
  with_jumps_only(function() vim.cmd("wshada! " .. vim.fn.fnameescape(session_file(".shada"))) end)
end

vim.api.nvim_create_autocmd("VimLeavePre", {
  callback = function()
    if vim.g.no_sessions or not has_file() then return end
    -- A zoomed window (<leader>z) is a tab of its own, which would come back as a second tab
    for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
      if vim.t[tab].zoomed and #vim.api.nvim_list_tabpages() > 1 then
        vim.api.nvim_set_current_tabpage(tab)
        vim.cmd("tabclose")
      end
    end
    -- Git's side of a diff (<leader>o) and the blame pane (gb) would come back as an empty window that errors
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win)):match("^git[%a-]*://") then
        pcall(vim.api.nvim_win_close, win, true)
      end
    end
    vim.cmd("silent! diffoff!")
    save()
  end,
})

-- Also saved each time nvim loses focus (another tmux pane or window), in case it's killed rather than quit. That
-- takes a few milliseconds. While a window is zoomed or a diff is open it's left to the save on quit, which
-- closes them first
vim.api.nvim_create_autocmd("FocusLost", {
  callback = function()
    if vim.g.no_sessions or not has_file() or #vim.api.nvim_list_tabpages() > 1 then return end
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if vim.wo[win].diff then return end
    end
    save()
  end,
})

local M = {}

function M.delete()
  os.remove(session_file())
  os.remove(session_file(".shada"))
  vim.g.Notepad = nil
  require("core.notepad").set(false)
end

local function load()
  local file = session_file()
  if vim.g.no_sessions or not vim.uv.fs_stat(file) then return end
  -- Without redraws while it opens each buffer and split in turn
  local lazy = vim.o.lazyredraw
  vim.o.lazyredraw = true
  vim.cmd("silent! source " .. vim.fn.fnameescape(file))
  vim.o.lazyredraw = lazy
  if vim.g.Notepad then require("core.notepad").set(true) end
end

vim.api.nvim_create_user_command("SessionLoad", load, { desc = "Open this folder's last session" })

-- Started without a file, the session opens, unless a -c command or stdin already filled the window (before
-- core/intro.lua's VimEnter, which then sees a file and leaves the start page out). nested, so the files it opens
-- get their filetype, highlighting and language servers. Then the jumps nvim read at startup, from every folder,
-- are swapped for this folder's
vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  nested = true,
  callback = function()
    local buf = vim.api.nvim_get_current_buf()
    if vim.fn.winnr("$") == 1 and vim.api.nvim_buf_get_name(buf) == "" and not vim.bo[buf].modified
      and vim.api.nvim_buf_line_count(buf) == 1 and vim.bo[buf].buftype == "" then
      load()
    end
    for _, win in ipairs(vim.api.nvim_list_wins()) do vim.api.nvim_win_call(win, function() vim.cmd("clearjumps") end) end
    local file = session_file(".shada")
    if not vim.g.no_sessions and vim.uv.fs_stat(file) then
      with_jumps_only(function() vim.cmd("rshada " .. vim.fn.fnameescape(file)) end)
    end
  end,
})


return M
