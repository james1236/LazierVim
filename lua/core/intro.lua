-- Started without a file or session, nvim shows its logo and version with a few of the cheat sheet's keys, picked at
-- random each time, in place of its own intro. Any other buffer replaces it, and i, a or o starts an empty one
vim.opt.shortmess:append("I")

local M = {}
local count = 6 -- Random keys
-- LuaJIT picks the same numbers each start unless seeded
math.randomseed(vim.uv.hrtime())
local bar_w = 44

-- Keys whose line, with the others picked, fits between the bars, and the cheat sheet last after a blank line
local function pick_keys()
  local cheatsheet = require("core.cheatsheet")
  local pool = {}
  for _, section in ipairs(cheatsheet.collect()) do
    if section[1] ~= "Other" then vim.list_extend(pool, section[2]) end
  end
  local keys = { { "Space Space", "All keys" } }
  local key_w, desc_w = 0, 0
  for _, k in ipairs(keys) do
    key_w, desc_w = math.max(key_w, vim.fn.strdisplaywidth(k[1])), math.max(desc_w, vim.fn.strdisplaywidth(k[2]))
  end
  while #keys < count + 1 and #pool > 0 do
    local item = table.remove(pool, math.random(#pool))
    if item[1] == "<leader><leader>" then goto next end
    local key = cheatsheet.readable(item[1])
    local kw, dw = math.max(key_w, vim.fn.strdisplaywidth(key)), math.max(desc_w, vim.fn.strdisplaywidth(item[2]))
    if kw + 4 + dw <= bar_w then
      table.insert(keys, #keys, { key, item[2] })
      key_w, desc_w = kw, dw
    end
    ::next::
  end
  return keys, key_w
end

local ns = vim.api.nvim_create_namespace("intro")

-- Draws the screen into buf, centred in win
local function draw(buf, win, keys, key_w)
  local bar = string.rep("─", bar_w)
  -- Rows: { text, centred on its own }, with the keys as one block under the bar
  local rows = { { "│ ╲ ││" }, { "││╲╲││" }, { "││ ╲ │" }, { "" }, { "NVIM v" .. tostring(vim.version()):gsub("%+.*", "") },
    { bar } }
  for i, k in ipairs(keys) do
    if i == #keys then table.insert(rows, { "" }) end
    table.insert(rows, { k[1] .. string.rep(" ", key_w - vim.fn.strdisplaywidth(k[1]) + 4) .. k[2], key = k })
  end
  table.insert(rows, { bar })

  local width, height = vim.api.nvim_win_get_width(win), vim.api.nvim_win_get_height(win)
  local block_left = math.floor((width - bar_w) / 2) -- In line with the bars
  local top = math.max(0, math.floor((height - #rows) / 2) - 1)
  local lines = {}
  for _ = 1, top do table.insert(lines, "") end
  for _, row in ipairs(rows) do
    local left = (row.key or row[1] == "") and block_left or math.floor((width - vim.fn.strdisplaywidth(row[1])) / 2)
    table.insert(lines, string.rep(" ", math.max(0, left)) .. row[1])
  end

  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local function hl(row, group, from, to)
    vim.hl.range(buf, ns, group, { top + row - 1, from }, { top + row - 1, to or -1 })
  end
  -- nvim's own colours: the logo's left stroke in Special, the rest and the version in String
  for row = 1, 3 do
    local start = #lines[top + row]:match("^ *")
    local split = start + #vim.fn.strcharpart(rows[row][1], 0, 2)
    hl(row, "Special", start, split)
    hl(row, "String", split)
  end
  hl(5, "String", 0)
  for row, r in ipairs(rows) do
    if r[1] == bar then hl(row, "NonText", 0) end
    if r.key then
      local start = #lines[top + row]:match("^ *")
      hl(row, "Special", start, start + #r.key[1])
    end
  end
end

function M.show()
  local keys, key_w = pick_keys()
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_create_buf(false, true)
  draw(buf, win, keys, key_w)
  vim.bo[buf].bufhidden = "wipe"
  vim.api.nvim_win_set_buf(win, buf)
  for _, opt in ipairs({ "number", "relativenumber", "cursorline", "list" }) do vim.wo[win][0][opt] = false end
  vim.wo[win][0].signcolumn = "no"
  vim.wo[win][0].statuscolumn = ""
  for _, lhs in ipairs({ "i", "a", "o", "I", "A", "O" }) do
    vim.keymap.set("n", lhs, "<cmd>enew<cr>" .. lhs, { buffer = buf, nowait = true })
  end
  -- Centred again, with the same keys, when its window changes size, in the window you're in if several show it (as
  -- focus mode's does). Other popups don't count: the theme picker's shows this buffer for a moment while it opens
  vim.api.nvim_create_autocmd({ "VimResized", "WinResized", "WinEnter" }, {
    callback = function()
      if not vim.api.nvim_buf_is_valid(buf) then return true end -- Wiped once it's left: removes this autocmd
      local wins = vim.tbl_filter(function(w)
        return vim.api.nvim_win_get_config(w).relative == "" or vim.w[w].focus_mode
      end, vim.fn.win_findbuf(buf))
      local cur = vim.api.nvim_get_current_win()
      local shown = vim.tbl_contains(wins, cur) and cur or wins[1]
      if shown then draw(buf, shown, keys, key_w) end
    end,
  })
end

vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = function()
    local buf = vim.api.nvim_get_current_buf()
    if vim.fn.argc() > 0 or vim.api.nvim_buf_get_name(buf) ~= "" or vim.bo[buf].modified
      or #vim.tbl_filter(function(w) return vim.api.nvim_win_get_config(w).relative == "" end, vim.api.nvim_list_wins()) > 1
      or vim.api.nvim_buf_line_count(buf) > 1 then
      return
    end
    M.show()
  end,
})

return M
