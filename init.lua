-- Needs Neovim 0.13+. Plugins are managed by the built-in vim.pack: `:packupdate` shows what changed in each
-- plugin and applies it on `:write`, and nvim-pack-lock.json pins the versions
vim.g.mapleader = " "

-- The files in lua/ are the settings, and lua/core/ has what makes them work
require("core.keys") -- First, to see where every key is set
require("core.messages")
require("options")
require("core.environment")
require("core.files")
require("plugins")
require("core.theme")
require("statusline")
require("lsp")
require("search")
require("explorer")
require("keymaps")
require("core.macros")
require("core.windows")
require("core.buffers")
require("core.unsaved")
require("core.toggles")
require("core.run")
require("core.notepad")
require("core.session")
require("core.cheatsheet")
require("core.focus")
require("core.intro")
require("core.popups")

-- Settings kept out of git, in lua/local/init.lua (README.md)
if vim.uv.fs_stat(vim.fn.stdpath("config") .. "/lua/local/init.lua") then require("local") end
