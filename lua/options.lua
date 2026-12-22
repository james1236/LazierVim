local o = vim.o

-- No remote plugins are used, so there's no need for nvim's Python, Node, Perl and Ruby hosts
for _, provider in ipairs({ "python3", "node", "perl", "ruby" }) do
  vim.g["loaded_" .. provider .. "_provider"] = 0
end

o.number = true
o.numberwidth = 1
-- One narrow column on the left: the line number, coloured by the line's worst diagnostic, then one cell for git's
-- change bar (core/gutter.lua). The sign column is off
o.signcolumn = "no"
o.statuscolumn = "%!v:lua.require'core.gutter'.draw()"
o.cursorline = true
o.scrolloff = 13
o.showcmd = false -- Keys typed so far, like the d of dw
o.showtabline = 0 -- Shown once there are tabs (core/windows.lua)
-- A closed tab goes back to the one used last, as nvim would otherwise go to the one after it: after a zoom
-- (<leader>z), the zoom tab's neighbour instead of the tab zoomed from
o.tabclose = "uselast"
o.laststatus = 3
o.cmdheight = 0 -- The command line shows over the bottom line while you type in it
o.showmode = false -- The statusline shows the mode
o.fillchars = "eob: "
o.winborder = "rounded"
o.wrap = false
o.linebreak = true
o.splitright = true
o.splitbelow = true
o.splitkeep = "screen"
o.mouse = "a"
o.confirm = true
o.undofile = true
o.fixendofline = false -- Saving doesn't add a missing newline at the end of the file, which git shows as a change
-- Saving never changes the file: .editorconfig files (read by nvim itself) still set the indent, but not what saving
-- does (trimming trailing spaces, adding a final newline, changing line endings or the character set)
for _, property in ipairs({ "trim_trailing_whitespace", "insert_final_newline", "end_of_line", "charset" }) do
  require("editorconfig").properties[property] = nil
end
o.updatetime = 200
o.timeoutlen = 1000 -- Time to finish a key sequence like <leader>f
o.virtualedit = "block"
o.jumpoptions = "view"
o.ignorecase = true
o.smartcase = true
o.grepprg = "rg --vimgrep --smart-case"
o.expandtab = true
o.shiftwidth = 2
o.tabstop = 2
o.shiftround = true
o.conceallevel = 2
o.foldlevel = 99
o.foldmethod = "expr"
o.foldexpr = "v:lua.vim.treesitter.foldexpr()"
o.foldtext = ""
o.sessionoptions = "buffers,curdir,tabpages,winsize,folds,globals,skiprtp"

-- Completion pops up as you type, from the LSP ("o") and words in open buffers, after a short pause so it doesn't
-- flicker over Copilot's suggestion. Nothing is selected until you press Ctrl+N/P, so Enter is always a new line;
-- Ctrl+Y accepts
o.autocomplete = true
o.autocompletedelay = 150
o.complete = "o,.,w,b"
o.completeopt = "menuone,noselect,fuzzy"
o.pumheight = 8
-- Without this, "Pattern not found" shows on the bottom line whenever a word has nothing to complete
vim.opt.shortmess:append("c")

-- Indent guides: a bar at each indent level of leading spaces, and nothing for trailing spaces
o.list = true
local function indent_guides()
  local sw = vim.fn.shiftwidth()
  vim.opt_local.listchars = { tab = "▏ ", trail = " ", leadmultispace = "▏" .. string.rep(" ", sw - 1) }
end
vim.api.nvim_create_autocmd({ "BufWinEnter", "FileType" }, { callback = indent_guides })
vim.api.nvim_create_autocmd("OptionSet", { pattern = { "shiftwidth", "tabstop" }, callback = indent_guides })

-- System clipboard only through "+ (<leader>y, <leader>p) and "*. Without a clipboard tool, through OSC 52
-- (core/environment.lua)
o.clipboard = ""

vim.diagnostic.config({
  severity_sort = true,
  virtual_text = { spacing = 2, source = "if_many" },
  float = { source = "if_many" },
  signs = {
    text = { "", "", "", "" },
    numhl = { "DiagnosticSignError", "DiagnosticSignWarn", "DiagnosticSignInfo", "DiagnosticSignHint" },
  },
})

local au = vim.api.nvim_create_autocmd

-- No comment leader on lines started with o, O or Enter after a comment. ftplugins add it back when a file's type
-- is set, and BufEnter catches anything that sets it some other way
au({ "FileType", "BufEnter" }, { callback = function() vim.bo.formatoptions = vim.bo.formatoptions:gsub("[ro]", "") end })

au({ "TextYankPost", "TextPutPost" }, { callback = function() vim.hl.hl_op() end })

-- Open files where you left them
au("BufReadPost", {
  callback = function(ev)
    local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
    if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) and vim.bo[ev.buf].filetype ~= "gitcommit" then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- q closes windows that only show information (q is otherwise off, see keymaps.lua)
au("FileType", {
  pattern = { "help", "man", "qf", "checkhealth", "nvim-pack", "lspinfo", "pager", "gitsigns-blame" },
  callback = function(ev)
    vim.bo[ev.buf].buflisted = false
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = ev.buf, nowait = true })
  end,
})

-- Splits are evened out when nvim's screen changes size (the tmux pane is split, zoomed or resized), in every tab, as
-- LazyVim does. Ctrl+W = does it by hand
vim.api.nvim_create_autocmd("VimResized", { callback = function()
  local tab = vim.fn.tabpagenr()
  vim.cmd("tabdo wincmd =")
  vim.cmd("tabnext " .. tab)
end })
