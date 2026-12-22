-- Searches run in fzf, in one floating window with a preview. Esc closes it, Ctrl+J/K or the arrows move, Ctrl+U
-- clears the query, Ctrl+Q sends every result to the quickfix list, Shift+Up/Down scroll the preview, F2 makes it
-- fullscreen, F4 hides the preview, and F1 lists the rest. The keys that open them are in keymaps.lua
local M = {}

local exclude = "--exclude .git --exclude node_modules"

-- fzf-lua is loaded and set up the first time it's needed, not when nvim starts. Everything that uses it gets it from
-- here, so it's always set up first
local configured = false
local builtin_select = vim.ui.select
function M.fzf()
  local fzf = require("fzf-lua")
  if configured then return fzf end
  configured = true
  fzf.setup({
    winopts = {
      height = 0.85,
      width = 0.85,
      backdrop = 100,
      preview = { layout = "flex", flip_columns = 130, scrollbar = false },
    },
    keymap = {
      fzf = { true, ["ctrl-q"] = "select-all+accept" }, -- Ctrl+Q sends every match to the quickfix list
    },
    files = { cwd_prompt = false, fd_opts = "--color=never --type f --type l --hidden " .. exclude },
    grep = {
      rg_opts = "--column --line-number --no-heading --color=always --smart-case --hidden -g '!.git' -g '!node_modules'",
    },
    buffers = { sort_lastused = true, cwd_only = false },
    lsp = { jump1 = true, includeDeclaration = false, ignore_current_line = true },
    -- The preview shows the line that sets the key, and Enter goes to it
    keymaps = require("core.keys").search(),
  })
  fzf.register_ui_select() -- Code actions and other choices use the same window
  return fzf
end

-- Until then, vim.ui.select loads it and hands over
local function lazy_select(...)
  M.fzf()
  local select = vim.ui.select ~= lazy_select and vim.ui.select or builtin_select
  return select(...)
end
vim.ui.select = lazy_select

-- A function that runs fzf-lua's picker `name`
function M.picker(name)
  return function() return M.fzf()[name]() end
end

-- Files in nvim's folder. fzf ranks by how well each path matches, and paths that match equally well keep this
-- order: open buffers by last use, then recently opened files, then the rest by folder depth and name
function M.files()
  -- Debian and Ubuntu name it fdfind
  local fd = vim.fn.executable("fd") == 1 and "fd" or "fdfind"
  if vim.fn.executable(fd) == 0 then
    return vim.notify("fd isn't installed (https://github.com/sharkdp/fd#installation)", vim.log.levels.ERROR)
  end
  local cwd = vim.uv.cwd()
  local current = vim.api.nvim_buf_get_name(0)
  local seen, recent = {}, {}
  local function add(path)
    if path ~= "" and path ~= current and not seen[path] and vim.startswith(path, cwd .. "/") then
      seen[path] = true
      if vim.uv.fs_stat(path) then table.insert(recent, path:sub(#cwd + 2)) end
    end
  end
  local bufs = vim.fn.getbufinfo({ buflisted = 1 })
  table.sort(bufs, function(a, b) return a.lastused > b.lastused end)
  for _, b in ipairs(bufs) do add(b.name) end
  for _, f in ipairs(vim.v.oldfiles) do add(f) end

  local list = vim.fn.stdpath("run") .. "/recent-files"
  vim.fn.writefile(recent, list)
  -- Sorting waits for fd to finish, which takes too long in the home folder
  local sort = cwd == vim.env.HOME and "cat" or [[awk -F/ '{print NF "\t" $0}' | LC_ALL=C sort -t "	" -k1,1n -k2 | cut -f2-]]
  M.fzf().files({
    cmd = ("{ cat %s; %s --color=never --type f --type l --hidden %s | %s; } | awk '!seen[$0]++'"):format(
      vim.fn.shellescape(list), fd, exclude, sort),
    fzf_opts = { ["--tiebreak"] = "index" },
  })
end

return M
