-- <leader>n toggles notepad mode, for prose: lines wrap at word boundaries with their indent, line numbers are off,
-- spelling is checked, Copilot is off, and j/k, 0/$ and the arrow keys move by screen line. It's remembered in this folder's session
-- (as g:Notepad), and `v -n` starts with it on
local M = {}
local saved, copilot_was_on

local window_opts = { wrap = true, linebreak = true, breakindent = true, number = false, relativenumber = false,
  spell = true }

local function set_windows(values)
  for opt, value in pairs(values) do vim.o[opt] = value end -- New windows too
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_get_config(win).relative == "" and vim.bo[vim.api.nvim_win_get_buf(win)].buftype == "" then
      for opt, value in pairs(values) do vim.wo[win][opt] = value end
    end
  end
end

-- nvim gives a window back the options it had for a file when that file returns to it, which brought notepad's back
-- after it was turned off (and line numbers after <leader>un). So a file takes these from their global values, which
-- both set
vim.api.nvim_create_autocmd("BufWinEnter", { callback = function()
  if vim.bo.buftype ~= "" or vim.api.nvim_win_get_config(0).relative ~= "" then return end
  for opt in pairs(window_opts) do vim.wo[opt] = vim.go[opt] end
end })

local moves = { ["0"] = "g0", ["$"] = "g$", ["^"] = "g^", ["<Home>"] = "g<Home>", ["<End>"] = "g<End>",
  ["<Up>"] = "gk", ["<Down>"] = "gj" }

function M.set(on)
  if on == (saved ~= nil) then return end
  if on then
    saved = {}
    for opt in pairs(window_opts) do saved[opt] = vim.o[opt] end
    set_windows(window_opts)
    for lhs, rhs in pairs(moves) do vim.keymap.set({ "n", "x" }, lhs, rhs) end
    copilot_was_on = vim.lsp.is_enabled("copilot")
    if copilot_was_on then vim.lsp.enable("copilot", false) end
    vim.g.Notepad = 1
  else
    set_windows(saved)
    saved = nil
    for lhs in pairs(moves) do pcall(vim.keymap.del, { "n", "x" }, lhs) end
    if copilot_was_on then vim.lsp.enable("copilot") end
    vim.g.Notepad = nil
  end
  vim.cmd.redrawstatus({ bang = true })
end

function M.toggle() M.set(saved == nil) end

-- On at startup for `v -n`, or after a session that had it on is loaded (session.lua)
vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = function() if vim.g.Notepad then M.set(true) end end,
})

return M
