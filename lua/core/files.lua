-- Files changed outside nvim, swap files, and big files
local au = vim.api.nvim_create_autocmd

-- Reload files changed outside nvim
au({ "FocusGained", "TermClose", "TermLeave" }, { command = "checktime" })
-- A file changed outside nvim while it has unsaved changes here asks in a window (question.lua), in place of nvim's
-- line at the bottom. Everything else (reloading, a deleted file) is nvim's own
au("FileChangedShell", {
  callback = function(ev)
    if vim.v.fcs_reason ~= "conflict" then
      vim.v.fcs_choice = "ask"
      return
    end
    local key = require("core.question")({ title = "Changed outside nvim", keys = "y: load it, losing your changes   n: keep yours",
      lines = { vim.fn.fnamemodify(ev.file, ":~:.") .. " was changed by something else while it has unsaved changes" } })
    vim.v.fcs_choice = key == "y" and "reload" or ""
  end,
})

-- A swap file left by an nvim that stopped without saving (nvim skips the question when that nvim still runs) asks in
-- a window too
au("SwapExists", {
  callback = function(ev)
    if vim.v.swapchoice ~= "" then return end
    local info = vim.fn.swapinfo(vim.v.swapname)
    if info.error then return end
    local name = vim.fn.fnamemodify(ev.file, ":~:.")
    local lines = {
      ("%s was being edited by an nvim that stopped on %s"):format(name, os.date("%d %b at %H:%M", info.mtime)),
      info.dirty == 1 and "It had changes that weren't saved, which r gets back" or "It had no unsaved changes",
    }
    local key = require("core.question")({ title = "Swap file found", lines = lines,
      keys = "r: recover   d: delete the swap file   o: open read-only   q: don't open" })
    vim.v.swapchoice = ({ r = "r", d = "d", o = "o" })[key] or "q"
    -- What it had is now in the buffer, unsaved, and in a new swap file, so the old one would only ask again
    if key == "r" then
      local old = vim.v.swapname
      vim.schedule(function() os.remove(old) end)
    end
  end,
})

-- Files over 1 MB (vim.b.big_file) go without what works through the whole file: treesitter (3 s to open a
-- 1.2-million-line log for its folds, even with no parser for it, and 4 s for a one-line JSON; plugins.lua) and
-- mini.hipatterns (20 s for the first G in that log). Their folds are made by hand, and nvim's older regex
-- highlighting colours them
au("BufReadPre", { callback = function(ev)
  if vim.fn.getfsize(ev.match) <= 1024 * 1024 then return end
  vim.b[ev.buf].big_file = true
  vim.b[ev.buf].minihipatterns_disable = true
  vim.wo.foldmethod = "manual"
end })
-- A window keeps its fold method from file to file
au("BufWinEnter", { callback = function()
  if vim.bo.buftype == "" then vim.wo.foldmethod = vim.b.big_file and "manual" or "expr" end
end })
