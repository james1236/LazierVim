local gh = function(repo) return "https://github.com/" .. repo end

-- Build steps, run after a plugin is installed or updated
vim.api.nvim_create_autocmd("PackChanged", {
  callback = function(ev)
    local name, kind = ev.data.spec.name, ev.data.kind
    if name == "nvim-treesitter" and kind == "update" then
      if not ev.data.active then vim.cmd.packadd("nvim-treesitter") end
      vim.cmd("TSUpdate")
    end
  end,
})

-- base46 and oil are held at a commit (version), as this config uses parts of them they don't document: base46's
-- functions are NvChad's own, and core/explorer.lua and core/unsaved.lua use oil's events and modules. :packupdate
-- leaves them alone. To update one, put the new commit here, :restart, :packupdate, and check themes or folders still
-- work
vim.pack.add({
  gh("nvim-tree/nvim-web-devicons"),
  { src = gh("NvChad/base46"), version = "d870ec89a7b2f28c4accce515f97b7bcc5b9d200" }, -- Themes
  gh("nvim-treesitter/nvim-treesitter"),
  gh("neovim/nvim-lspconfig"),
  gh("mason-org/mason.nvim"),
  gh("mason-org/mason-lspconfig.nvim"),
  gh("ibhagwan/fzf-lua"),
  { src = gh("stevearc/oil.nvim"), version = "4111fbea7a68b1f64527f3e531f78be895b286ee" },
  gh("lewis6991/gitsigns.nvim"),
  gh("MeanderingProgrammer/render-markdown.nvim"),
  gh("nvim-mini/mini.hipatterns"),
  gh("Eandrju/cellular-automaton.nvim"),
}, { confirm = false }) -- Installs missing plugins without asking first

-- Parsers are compiled by the tree-sitter CLI. Highlighting, folds and indents come from them
require("core.installing").parsers({
  "bash", "c", "cmake", "cpp", "css", "diff", "gitcommit", "html", "javascript", "json", "lua", "luadoc", "markdown",
  "markdown_inline", "php", "python", "query", "regex", "toml", "tsx", "typescript", "vim", "vimdoc", "yaml",
})
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("start_treesitter", {}),
  callback = function(ev)
    if vim.b[ev.buf].big_file then return end -- nvim's older highlighting instead (core/files.lua)
    if pcall(vim.treesitter.start, ev.buf) then
      vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
})

require("gitsigns").setup()
vim.cmd.packadd("nvim.undotree") -- Built in: :Undotree
require("render-markdown").setup({ latex = { enabled = false } })

local hipatterns = require("mini.hipatterns")
local word = function(w) return "%f[%w]()" .. w .. "()%f[%W]" end
hipatterns.setup({
  highlighters = {
    fixme = { pattern = { word("FIXME"), word("FIX"), word("BUG") }, group = "MiniHipatternsFixme" },
    hack = { pattern = { word("HACK"), word("WARN"), word("WARNING") }, group = "MiniHipatternsHack" },
    todo = { pattern = word("TODO"), group = "MiniHipatternsTodo" },
    note = { pattern = { word("NOTE"), word("INFO") }, group = "MiniHipatternsNote" },
    hex_color = hipatterns.gen_highlighter.hex_color(),
  },
})
