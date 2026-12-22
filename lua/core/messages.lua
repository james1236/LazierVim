-- Messages show on the bottom line for a few seconds, without a "Press ENTER" prompt. `g<` or :messages opens them
-- all in a normal buffer. ui2 is still experimental in nvim, and the changes below reach into it, so an update that
-- moves things only loses them
local ok, ui2 = pcall(require, "vim._core.ui2")
if not ok then return end
ui2.enable({ msg = { targets = "cmd" } })

-- E21 ("Cannot make changes, 'modifiable' is off") comes from typing an edit key in a read-only buffer like the
-- cheat sheet or help, where nothing changing already shows it, so it isn't shown.
-- Errors that come from a mispressed key (a mark not set, no alternate file, the search hitting the bottom, another
-- file in a pane that keeps its own) show in grey instead of red
local mispress = { E19 = 1, E20 = 1, E23 = 1, E194 = 1, E35 = 1, E36 = 1, E37 = 1, E42 = 1, E73 = 1, E78 = 1, E85 = 1, E86 = 1,
  E348 = 1, E349 = 1, E384 = 1, E385 = 1, E387 = 1, E388 = 1, E426 = 1, E433 = 1, E434 = 1, E441 = 1, E444 = 1,
  E446 = 1, E447 = 1, E486 = 1, E492 = 1, E553 = 1, E776 = 1, E1513 = 1 }
vim.api.nvim_set_hl(0, "MispressMsg", { link = "Comment", default = true })
local has_messages, messages = pcall(require, "vim._core.ui2.messages")
if not (has_messages and type(messages.msg_show) == "function") then return end
local msg_show = messages.msg_show
messages.msg_show = function(kind, content, ...)
  local text = content[1] and tostring(content[1][2]) or ""
  -- Lua code that edits (nvim's gc, a plugin's key) fails with a stack trace instead of E21, so any error about it goes
  local whole = table.concat(vim.tbl_map(function(chunk) return tostring(chunk[2]) end, content))
  if (kind == "emsg" or kind:find("err")) and (whole:find("E21:") or whole:find("not 'modifiable'")) then return end
  -- While parsers and language servers install, one line counts them instead (installing.lua)
  local installing = package.loaded["core.installing"]
  if installing and installing.hides(text) then return end
  local code = text:match("^(E%d+):")
  -- echoerr is how vim.notify shows errors, as the folder view's close does (explorer.lua)
  if (kind == "emsg" or kind == "echoerr") and (mispress[code] or text:lower():find("^no previous")) then
    local grey = vim.api.nvim_get_hl_id_by_name("MispressMsg")
    content = vim.tbl_map(function(chunk) return { chunk[1], chunk[2], grey } end, content)
  end
  return msg_show(kind, content, ...)
end
