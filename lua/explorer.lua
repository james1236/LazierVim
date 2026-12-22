-- Folders open as editable buffers (oil.nvim): rename or delete a line, add a line for a new file (ending in / for
-- a folder), cut and paste lines to move files, then Enter or :w lists it all and applies it on y. Leaving the folders
-- with changes not applied lists them too, to apply or discard. The folder's path is shown above it, with a note while
-- any folder has changes not applied. Files git sees as changed are coloured, with git's letter for the change after
-- them, and so are folders with changes inside. - opens the current file's folder (keymaps.lua)
local explorer = require("core.explorer")

require("oil").setup({
  view_options = { show_hidden = true, is_always_hidden = function(name) return name == ".." or name == ".git" end },
  skip_confirm_for_simple_edits = false, -- Every change is listed before it's applied anyway
  prompt_save_on_select_new_entry = false, -- l asks in its place
  win_options = { winbar = "%!v:lua.require'core.explorer'.winbar()" },
  -- Folders stay loaded after you leave them, so Ctrl+O can go back to them (by default oil unloads them after 2 s,
  -- which drops them from the jump list)
  ---@diagnostic disable-next-line: assign-type-mismatch (oil's type says a number, but its docs offer false)
  cleanup_delay_ms = false,
  -- Renaming a file also updates its imports, if the language server answers in time (vtsls can take a few seconds).
  -- Files changed that way are saved, unless they already had unsaved changes of yours
  lsp_file_methods = { timeout_ms = 5000, autosave_changes = "unmodified" },
  -- Keys that leave the folders ask about changes not applied first, while the folder is still on screen
  keymaps = {
    ["q"] = { desc = "Close", nowait = true, callback = explorer.close },
    -- Beside j and k, in place of oil's Enter and Backspace. Renaming moves along the line with w, e and the like instead
    ["l"] = { desc = "Open", callback = explorer.open },
    ["h"] = { "actions.parent", desc = "Up a folder" },
    ["<CR>"] = { desc = "Apply changes", callback = explorer.apply },
    ["-"] = { desc = "Back to the file", callback = explorer.back },
    ["<C-c>"] = false, -- Same as q
    ["<leader>w"] = { desc = "Close window", callback = explorer.close_window },
    ["<C-w>c"] = { desc = "Close window", callback = explorer.close_window },
    ["<C-w>q"] = { desc = "Close window", callback = function() require("core.unsaved").quit(false) end }, -- As :q
    ["<C-h>"] = false, ["<C-l>"] = false, -- Ctrl+H/L move between windows
  },
})
