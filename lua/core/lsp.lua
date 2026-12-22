-- What lsp.lua's servers need to work here: clangd's command and Copilot set by folder, lua_ls knowing nvim's and the
-- plugins' Lua, gd and K finding symbols in code clangd skips, completion and shading other uses of the symbol under the
-- cursor
local folders = require("core.folders")
local M = {}

-- clangd and Copilot depend on nvim's folder (folder-settings.json), and change with it (:cd). clangd's command is
-- lsp.lua's unless the folder has its own
local clangd_cmd = vim.lsp.config.clangd and vim.lsp.config.clangd.cmd
local function set_clangd(cwd)
  local cmd = folders.get(cwd, "clangd")
  vim.lsp.config("clangd", { cmd = cmd and vim.tbl_map(vim.fn.expand, cmd) or clangd_cmd })
end
set_clangd(vim.fn.getcwd())

-- Copilot suggestions show as grey text. They're off while nvim's folder, or the file's, has "copilot": false in
-- folder-settings.json, and when nvim is started with `--cmd 'let g:copilot_off=1'`
local function copilot_allowed(dir)
  return not vim.g.copilot_off and folders.get(dir, "copilot") ~= false
end
vim.lsp.config("copilot", {
  root_dir = function(buf, on_dir)
    if copilot_allowed(vim.fs.dirname(vim.api.nvim_buf_get_name(buf))) then on_dir(vim.fs.root(buf, ".git")) end
  end,
})
if copilot_allowed(vim.fn.getcwd()) then vim.lsp.enable("copilot") end
vim.api.nvim_create_autocmd("DirChanged", {
  callback = function()
    local cwd = vim.fn.getcwd()
    set_clangd(cwd)
    if not vim.g.Notepad then vim.lsp.enable("copilot", copilot_allowed(cwd)) end -- Notepad mode keeps it off
  end,
})
vim.lsp.inline_completion.enable()

vim.api.nvim_create_user_command("Copilot", function(args)
  local on = args.args == "enable"
  vim.g.copilot_off = not on or nil -- So a :cd doesn't turn it back on
  vim.lsp.enable("copilot", on)
  vim.notify("Copilot " .. (on and "on" or "off"))
end, { nargs = 1, complete = function() return { "enable", "disable" } end })

-- In this config and other folders laid out like it (with a lua folder: plugins, other nvim configs), lua_ls is given
-- nvim's Lua and every plugin's from the start, unless the folder has a .luarc.json of its own. Adding a plugin's only
-- once a file requires it makes lua_ls load the whole folder again, with warnings showing until it's done. Other Lua
-- projects go without, as loading it all delays lua_ls's first answers there by several seconds
vim.lsp.config("lua_ls", {
  before_init = function(_, config)
    local root = config.root_dir
    if not root or vim.uv.fs_stat(root .. "/.luarc.json") or vim.uv.fs_stat(root .. "/.luarc.jsonc") then return end
    local is_config = vim.uv.fs_realpath(root) == vim.uv.fs_realpath(vim.fn.stdpath("config"))
    if not is_config and vim.fn.isdirectory(root .. "/lua") == 0 then return end
    local library = { vim.env.VIMRUNTIME .. "/lua", "${3rd}/luv/library" }
    for _, plugin in ipairs(vim.pack.get(nil, { info = false })) do
      if vim.uv.fs_stat(plugin.path .. "/lua") then table.insert(library, plugin.path .. "/lua") end
    end
    config.settings.Lua = vim.tbl_deep_extend("force", config.settings.Lua --[[@as table]] or {}, {
      runtime = { version = "LuaJIT", path = { "lua/?.lua", "lua/?/init.lua" } },
      workspace = { library = library, checkThirdParty = false },
    })
  end,
})

-- Accepts Copilot's suggestion, closing the completion menu first
function M.accept()
  if vim.fn.pumvisible() == 1 then vim.api.nvim_feedkeys(vim.keycode("<C-e>"), "n", false) end
  vim.schedule(function() vim.lsp.inline_completion.get() end)
end

local function hover() vim.lsp.buf.hover({ max_height = 20, max_width = 90 }) end

-- Code in a false #if is skipped by clangd, so gd and K find nothing there. They then look the word under the cursor
-- up among the project's symbols, and go to or describe the one with that exact name
local function with_fallback(method, normal, fallback)
  local params = vim.lsp.util.make_position_params(0, "utf-16")
  vim.lsp.buf_request_all(0, method, params, function(results)
    for _, r in pairs(results) do
      local found = r.result and (r.result.contents or (r.result.uri and r.result) or r.result[1])
      if found then return normal() end
    end
    local word = vim.fn.expand("<cword>")
    vim.lsp.buf_request_all(0, "workspace/symbol", { query = word }, function(symbols)
      for id, r in pairs(symbols) do
        for _, s in ipairs(r.result or {}) do
          if s.name == word and s.location.range then return fallback(s.location, vim.lsp.get_client_by_id(id)) end
        end
      end
      vim.notify("Nothing found for " .. word)
    end)
  end)
end

local function jump_to(location, client)
  vim.lsp.util.show_document(location, client.offset_encoding, { focus = true })
end

-- The server only describes files it has open, so the symbol's file is loaded (hidden) first, waiting up to 3 s for
-- the server to take it
local function hover_at(location, client)
  local buf = vim.uri.to_buf(location.uri)
  vim.fn.bufload(buf)
  local function request()
    client:request("textDocument/hover", { textDocument = { uri = location.uri }, position = location.range.start },
      function(_, result)
        if not (result and result.contents) then return vim.notify("Nothing found") end
        local lines = vim.lsp.util.convert_input_to_markdown_lines(result.contents)
        vim.lsp.util.open_floating_preview(lines, "markdown", { max_height = 20, max_width = 90, focus_id = "hover" })
      end, buf)
  end
  local waited, timer = 0, assert(vim.uv.new_timer())
  timer:start(0, 20, vim.schedule_wrap(function()
    waited = waited + 20
    if not timer:is_closing() and (vim.lsp.buf_is_attached(buf, client.id) or waited >= 3000) then
      timer:close()
      request()
    end
  end))
end

function M.definition()
  with_fallback("textDocument/definition", require("search").picker("lsp_definitions"), jump_to)
end
function M.hover() with_fallback("textDocument/hover", hover, hover_at) end

vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    if client and client:supports_method("textDocument/completion") then
      -- Lets Ctrl+Y also add imports and expand snippets ('autocomplete' opens the menu)
      vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = false })
    end
    -- Other uses of the symbol under the cursor are shaded after a pause, until the cursor moves or you type
    if client and client:supports_method("textDocument/documentHighlight") then
      local group = vim.api.nvim_create_augroup("lsp_references_" .. ev.buf, { clear = true })
      vim.api.nvim_create_autocmd("CursorHold", { group = group, buffer = ev.buf, callback = function()
        vim.lsp.buf.clear_references()
        vim.lsp.buf.document_highlight()
      end })
      vim.api.nvim_create_autocmd({ "CursorMoved", "InsertEnter", "BufLeave" }, { group = group, buffer = ev.buf,
        callback = vim.lsp.buf.clear_references })
    end
  end,
})

-- clangd marks code in a false #if (inactive) as a comment, which greys it out. Clearing that keeps its syntax colours
local function show_inactive_code()
  for _, lang in ipairs({ "c", "cpp" }) do vim.api.nvim_set_hl(0, "@lsp.type.comment." .. lang, {}) end
end
show_inactive_code()
vim.api.nvim_create_autocmd("ColorScheme", { callback = show_inactive_code })

return M
