-- Language servers are installed by Mason and started by nvim for the filetypes in nvim-lspconfig's configs. Their
-- keys are in keymaps.lua
require("mason").setup()
require("core.installing").servers() -- One line counts what installs, in place of a message for each
require("mason-lspconfig").setup({
  ensure_installed = {
    "bashls", "clangd", "copilot", "html", "jsonls", "lua_ls", "marksman", "neocmake", "pyright", "ruff", "stylua",
    "vtsls",
  },
  automatic_enable = { exclude = { "copilot" } }, -- Enabled outside some folders (core/lsp.lua)
})

-- Saving never changes the file: servers are told nvim can't apply edits they make just before a save (none of the
-- ones installed here do, but a new one could). options.lua does the same for .editorconfig files
vim.lsp.config("*", { capabilities = { textDocument = { synchronization = { willSaveWaitUntil = false } } } })

-- Lua is formatted by stylua's server (reading stylua.toml), so lua_ls's own formatter is off
vim.lsp.config("lua_ls", { settings = { Lua = { format = { enable = false } } } })

vim.lsp.config("vtsls", {
  handlers = {
    -- Hide hints that aren't problems:
    --   7044  "parameter implicitly has an 'any' type, but a better type may be inferred from usage": in .js files
    --         there is no syntax to act on it
    --   80001 "File is a CommonJS module; it may be converted to an ES module"
    ["textDocument/publishDiagnostics"] = function(err, result, ctx)
      if result and result.diagnostics then
        result.diagnostics = vim.tbl_filter(function(d)
          return d.code ~= 7044 and d.code ~= 80001
        end, result.diagnostics)
      end
      return vim.lsp.diagnostic.on_publish_diagnostics(err, result, ctx)
    end,
  },
})

-- A folder can set its own in folder-settings.json
vim.lsp.config("clangd", {
  cmd = { "clangd", "--header-insertion=never", "--offset-encoding=utf-16", "--background-index" },
})

vim.lsp.config("arduino_language_server", {
  cmd = { "arduino-language-server", "-cli", vim.fn.exepath("arduino-cli"), "-cli-config", "./arduino-cli.yaml" },
})

-- Replace nvim's gr* defaults with gr on its own (references, keymaps.lua)
for _, lhs in ipairs({ "grr", "grn", "gra", "gri", "grt", "grx" }) do
  pcall(vim.keymap.del, { "n", "x" }, lhs)
end

require("core.lsp")
