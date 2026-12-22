-- Where each key was set, for the key search (<leader>K, and / in the cheat sheet) to show, and go to on Enter. nvim
-- only knows the function a Lua key runs, which is often a small wrapper or in another file, and for a key that types
-- other keys it knows no line at all
local M = {}
local where = {} -- Mode and keys (as typed, <leader> and the like replaced) -> { path, line }

local set = vim.keymap.set
---@diagnostic disable-next-line: duplicate-set-field
function vim.keymap.set(modes, lhs, rhs, opts)
  -- The line that called it. A helper that calls it as a tail call (return vim.keymap.set(...)) leaves no frame of its
  -- own, so the line is the helper's caller's
  local info = debug.getinfo(2, "Sl")
  if info and info.source:sub(1, 1) == "@" then
    local keys = vim.keycode(lhs)
    for _, mode in ipairs(type(modes) == "table" and modes or { modes }) do
      where[mode .. keys] = { path = info.source:sub(2), line = info.currentline }
    end
  end
  -- A tail call too, or :verbose map would say every key was set here
  return set(modes, lhs, rhs, opts)
end

-- Where the key on a line of the key search was set, if it was set with vim.keymap.set
local function find(line)
  local mode, lhs = (line or ""):match("^(.-)│(.-)│")
  if not mode then return end
  return where[vim.trim(mode) .. vim.keycode(vim.trim(lhs))]
end

-- The key search's settings (search.lua): its preview shows the line, and Enter goes to it. Keys set some other way
-- (by nvim itself, or a plugin) go where fzf-lua finds. fzf-lua copies its settings, which a previewer class of its own
-- can't go through (it refers to itself), so its key search's previewer is changed in place. That's a part of fzf-lua
-- it doesn't document: if an update takes it away, the preview shows what fzf-lua finds instead
function M.search()
  local fzf = require("fzf-lua")
  local ok, builtin = pcall(require, "fzf-lua.previewer.builtin")
  local previewer = ok and type(builtin) == "table" and builtin.keymaps
  if previewer and type(previewer.parse_entry) == "function" then
    local parse = previewer.parse_entry
    function previewer:parse_entry(line) return find(line) or parse(self, line) end
  end
  return {
    actions = {
      enter = function(selected, opts)
        local found = find(selected[1])
        if not found then return (fzf.actions.keymap_edit or fzf.actions.keymap_apply)(selected, opts) end
        fzf.actions.file_edit({ ("%s:%d:1:"):format(found.path, found.line) }, opts)
      end,
    },
  }
end

return M
