-- Every key this config sets, apart from keys inside its own windows (the folders' are in explorer.lua). Keys with a
-- description show in the cheat sheet (<leader><leader>).
--
--   map(modes, keys, action, description, options)
--
-- modes is one or more mode letters ("n", "nx"), action is keys to type or a function, and options are any of
-- vim.keymap.set's ({ expr = true }), which can also go in place of the description
local function map(modes, lhs, rhs, desc, opts)
  if type(desc) == "table" then desc, opts = nil, desc end
  -- A tail call, so the key search goes to the line that called map (core/keys.lua)
  return vim.keymap.set(vim.split(modes, ""), lhs, rhs, vim.tbl_extend("force", opts or {}, { desc = desc }))
end
-- core.buffers.quit runs quit() from lua/core/buffers.lua, looked up when the key is pressed
local core = setmetatable({}, { __index = function(_, file)
  return setmetatable({}, { __index = function(_, fn)
    return function(...) return require("core." .. file)[fn](...) end
  end })
end })
local picker = require("search").picker

-- Centered motions
map("n", "{", "<C-u>zz", "Scroll up centered")
map("n", "}", "<C-d>zz", "Scroll down centered")
-- ( and ) jump by paragraph, as { and } do in nvim (sentence jumps are rarely any use in code)
map("nxo", "(", "{", "Previous paragraph")
map("nxo", ")", "}", "Next paragraph")
map("n", "n", "nzz")
map("n", "N", "Nzz")
map("n", "G", "Gzz")
map("n", "<C-i>", "<C-i>zz")
map("n", "<C-o>", "<C-o>zz")

-- Esc also hides the search highlights, including the Esc that leaves insert mode (from LazyVim)
map("ni", "<Esc>", "<cmd>nohlsearch<cr><Esc>")
map("n", "C", "cc", "Replace line and indent")

-- q is too easy to hit by mistake, so macros record with Alt+q, always in register q (core/macros.lua)
map("n", "q", "<nop>")
map("n", "<M-q>", core.macros.record, "Record / stop macro (@q)", { expr = true })
map("n", "q=", "q=", "Multicursor follow mode")

map("n", "yc", "yygccp", "Duplicate and comment", { remap = true })
map("n", "<leader>/", "gcc", "Comment line", { remap = true })
map("x", "<leader>/", "gc", "Comment selection", { remap = true })

-- core.environment.clipboard finds a way to reach the clipboard, then the keys go on
local function clipboard(keys) return function() core.environment.clipboard() return '"+' .. keys end end
map("nx", "<leader>y", clipboard("y"), "Yank to system clipboard", { expr = true })
map("nx", "<leader>Y", clipboard("Y"), "Yank to system clipboard", { expr = true })
map("n", "<leader>p", clipboard("p"), "Paste system clipboard", { expr = true })

-- I and A in line-visual mode insert on every line
map("x", "I", function() return vim.fn.mode() == "V" and "^<C-v>I" or "I" end, { expr = true })
map("x", "A", function() return vim.fn.mode() == "V" and "$<C-v>A" or "A" end, { expr = true })
-- ig is the whole file (vig selects all, yig copies it, cig replaces it), from LazyVim's mini.ai
map("x", "ig", "<Esc>ggVG", "Whole file")
map("o", "ig", "<cmd>normal! ggVG<cr>", "Whole file")
map("x", "<", "<gv")
map("x", ">", ">gv")
-- j and k move by screen line through wrapped lines, unless given a count (5j still moves 5 lines)
map("nx", "j", "v:count == 0 ? 'gj' : 'j'", { expr = true })
map("nx", "k", "v:count == 0 ? 'gk' : 'k'", { expr = true })

-- Move lines
map("n", "<M-j>", "<cmd>execute 'move .+' . v:count1<cr>==", "Move line down")
map("n", "<M-k>", "<cmd>execute 'move .-' . (v:count1 + 1)<cr>==", "Move line up")
map("i", "<M-j>", "<esc><cmd>m .+1<cr>==gi")
map("i", "<M-k>", "<esc><cmd>m .-2<cr>==gi")
map("x", "<M-j>", ":<C-u>execute \"'<,'>move '>+\" . v:count1<cr>gv=gv")
map("x", "<M-k>", ":<C-u>execute \"'<,'>move '<-\" . (v:count1 + 1)<cr>gv=gv")

-- Enter saves, in file buffers only
map("n", "<CR>", function()
  if vim.bo.buftype ~= "" or not vim.bo.modifiable then return "<CR>" end
  return "<cmd>w<cr>"
end, "Save", { expr = true })
map("n", "<leader>=", function() vim.lsp.buf.format() end, "Format file")

-- Buffers. Closing one and quitting ask first about anything that would be lost (core/buffers.lua)
map("n", "<leader>a", "<cmd>e #<cr>", "Previous buffer")
map("n", "<leader>q", core.buffers.quit, "Quit")
map("n", "<leader>x", core.buffers.close, "Close buffer")
map("n", "<leader>Q", core.buffers.forget_session, "Forget this folder's session")

-- Windows: h and v split the same ways as tmux's prefix h and v
map("n", "<leader>h", "<cmd>vsplit<cr>", "Split side by side")
map("n", "<leader>v", "<cmd>split<cr>", "Split top / bottom")
map("n", "<leader>w", "<C-w>c", "Close window")
map("n", "<C-w>m", "<cmd>vertical resize 30<cr>")
map("n", "<C-w>M", "<cmd>vertical resize 60<cr>")
map("n", "<leader>z", core.windows.zoom, "Zoom window")
map("n", "<leader>k", core.focus.toggle, "Focus mode")
-- Ctrl+H/J/K/L move to the nvim split that way, and at the edge to the tmux pane that way. While there are
-- multicursors, Ctrl+L clears them instead
map("n", "<C-h>", function() core.windows.go("h") end, "Go to left window or pane")
map("n", "<C-j>", function() core.windows.go("j") end, "Go to down window or pane")
map("n", "<C-k>", function() core.windows.go("k") end, "Go to up window or pane")
map("n", "<C-l>", function() core.windows.go("l") end, "Go to right window or pane")

-- Git: the old version and blame open in a pane left of the file (core/git_pane.lua)
map("n", "<leader>o", core.git_pane.old_version, "Old version (git diff)")
map("n", "gb", core.git_pane.blame, "Git blame")

-- Searches (search.lua)
map("n", "<leader>f", function() require("search").files() end, "Files")
map("n", "<leader>b", picker("buffers"), "Buffers")
map("n", "<leader>g", picker("live_grep"), "Grep")
map("x", "<leader>g", picker("grep_visual"), "Grep selection")
map("n", "<leader>*", picker("grep_cword"), "Grep word under cursor")
map("n", "<leader>'", picker("resume"), "Resume last search")
map("n", "<leader>s", picker("lsp_document_symbols"), "Symbols in file")
map("n", "<leader>S", picker("lsp_live_workspace_symbols"), "Symbols in project")
map("n", "<leader>d", picker("diagnostics_document"), "Diagnostics in file")
map("n", "<leader>D", function() vim.diagnostic.setqflist({ title = "Diagnostics" }) end, "Diagnostics in open files")
map("n", "<leader>i", picker("helptags"), "Information (help pages)")
map("n", "<leader>M", picker("manpages"), "Man pages")
map("n", "<leader>K", picker("keymaps"), "Keys")

-- Language servers, in files that have one (lsp.lua)
vim.api.nvim_create_autocmd("LspAttach", { callback = function(ev)
  local function lsp(lhs, rhs, desc) return map("n", lhs, rhs, desc, { buffer = ev.buf, nowait = true }) end
  lsp("gd", core.lsp.definition, "Go to definition")
  lsp("gr", picker("lsp_references"), "References")
  lsp("gI", picker("lsp_implementations"), "Go to implementation")
  lsp("gy", picker("lsp_typedefs"), "Go to type definition")
  lsp("K", core.lsp.hover, "Hover")
  lsp("cd", vim.lsp.buf.rename, "Change definition (rename)")
  lsp("<leader>c", vim.lsp.buf.code_action, "Code action")
end })
map("i", "<M-l>", core.lsp.accept, "Accept Copilot suggestion")
map("i", "<M-]>", function() vim.lsp.inline_completion.select({ count = 1 }) end, "Next Copilot suggestion")
map("i", "<M-[>", function() vim.lsp.inline_completion.select({ count = -1 }) end, "Previous Copilot suggestion")

-- The floating terminal, and running this folder's command in it (core/run.lua)
map("n", "\\", core.run.toggle, "Floating terminal")
map("n", "<leader>r", core.run.run, "Run in floating terminal")
map("n", "<leader>R", core.run.set_command, "Change the run command")

-- Toggles, shown in the statusline while on (core/toggles.lua)
map("n", "<leader>uC", core.toggles.colorschemes, "Colorschemes")
map("n", "<leader>ub", core.toggles.light, "Light theme")
map("n", "<leader>ut", core.toggles.transparency, "Transparency")
map("n", "<leader>un", core.toggles.numbers, "Line numbers (everywhere)")
map("n", "<leader>ud", core.toggles.diagnostics, "Diagnostics")
map("n", "<leader>n", core.notepad.toggle, "Notepad mode (this folder)")

map("n", "-", function() require("oil").open() end, "Open this file's folder")
map("n", "<leader><leader>", function() core.cheatsheet.open("keys") end, "Cheat sheet")
map("n", "<leader>m", "<cmd>messages<cr>", "Messages")
map("n", "<C-g>", "1<C-g>", "Show full file path")
map("n", "<leader>G", core.grip.preview, "Markdown preview (grip)")
map("n", "<leader>F", "<cmd>silent! CellularAutomaton make_it_rain<cr>", "Fun")
-- Up and Down move through the : completion menu (nvim's own Down accepts the item and closes it)
map("c", "<Down>", function() return vim.fn.wildmenumode() == 1 and "<C-n>" or "<Down>" end, { expr = true })
map("c", "<Up>", function() return vim.fn.wildmenumode() == 1 and "<C-p>" or "<Up>" end, { expr = true })
