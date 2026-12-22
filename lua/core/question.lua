-- Asks questions in a window in the middle of the screen, at least half its width, over the rest of the screen dimmed,
-- with its border, title and keys in the warning colour, so it isn't missed and typed through. Keys typed before it
-- showed were meant for something else (yy in the file just gone back to, say), so they're dropped. Only the keys
-- listed count (in either case), and Ctrl+C where c is listed, as c. Others are
-- ignored: Esc, pressed out of habit, and clicks included. j and k (or the mouse wheel) scroll a list longer than the
-- window.
--   question(opts) asks once and returns the key pressed, in lower case
--   question.steps(items, opts) lists every item and asks about the top one, which leaves the list once answered
-- opts: title, lines (what it's about), keys (the answers, as "y: save   n: don't save"), colour(buf, ns) for the lines
local M = {}
local ns = vim.api.nvim_create_namespace("question")

local function open()
  -- nvim replays a mapping that changed the buffer at each extra cursor (multicursor), and in the replay every key
  -- read is Esc, so the question would be asked again and could never be answered. Asking ends them instead
  local cursors = vim.api.nvim_create_namespace("nvim.multicursor")
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do vim.api.nvim_buf_clear_namespace(buf, cursors, 0, -1) end
  local dim_buf = vim.api.nvim_create_buf(false, true)
  local dim = vim.api.nvim_open_win(dim_buf, false, { relative = "editor", row = 0, col = 0, width = vim.o.columns,
    height = vim.o.lines, style = "minimal", border = "none", focusable = false, zindex = 199 })
  -- With transparency, a colour here would be drawn solid, so the text behind is only faded
  vim.api.nvim_set_hl(0, "QuestionDim", { bg = vim.g.transparent and "NONE" or "#000000" })
  vim.wo[dim].winhighlight = "Normal:QuestionDim"
  vim.wo[dim].winblend = 60
  local q = { dim = dim, dim_buf = dim_buf, buf = vim.api.nvim_create_buf(false, true) }
  vim.w[dim].question = true -- popups.lua leaves it open
  return q
end

local function show(q, opts)
  q.allowed = {} -- The keys listed: "y: apply   d/n: discard" lists y, d and n
  for listed in opts.keys:gmatch("([%a/]+):") do
    if not listed:find("%a%a") then -- Single letters, not a word before a colon
      for letter in listed:gmatch("%a") do q.allowed[letter:lower()] = true end
    end
  end
  local lines = vim.tbl_map(function(line) return " " .. line end, opts.lines)
  local title, keys = " " .. opts.title .. " ", " " .. opts.keys .. " "
  vim.api.nvim_buf_clear_namespace(q.buf, ns, 0, -1)
  vim.api.nvim_buf_set_lines(q.buf, 0, -1, false, lines)
  if opts.colour then opts.colour(q.buf, ns) end
  local width = math.max(#title + 4, #keys + 4, math.floor(vim.o.columns / 2))
  for _, line in ipairs(lines) do width = math.max(width, vim.api.nvim_strwidth(line) + 1) end
  width = math.min(width, vim.o.columns - 4)
  local height = math.min(math.max(#lines, 1), vim.o.lines - 6)
  local config = { relative = "editor", width = width, height = height, row = math.floor((vim.o.lines - height) / 2) - 1,
    col = math.floor((vim.o.columns - width) / 2), title = title, title_pos = "center", footer = keys,
    footer_pos = "center" }
  if q.win then
    vim.api.nvim_win_set_config(q.win, config)
  else
    q.win = vim.api.nvim_open_win(q.buf, false, vim.tbl_extend("force", config, { style = "minimal", zindex = 200 }))
    vim.wo[q.win].winhighlight = "FloatBorder:DiagnosticWarn,FloatTitle:DiagnosticWarn,FloatFooter:DiagnosticWarn"
    vim.w[q.win].question = true
    -- A new window takes the current one's options, and an oil window's folds and conceal can hide the lines
    vim.wo[q.win][0].foldenable, vim.wo[q.win][0].conceallevel = false, 0
  end
  vim.api.nvim_win_set_cursor(q.win, { 1, 0 })
  vim.cmd.redraw()
end

local function key(q)
  -- Keys typed ahead are dropped. Endless keys mean they're replayed rather than typed (see open()), where the
  -- question is cancelled, or answered no where it can't be
  local typed = 0
  while vim.fn.getchar(0) ~= 0 do
    typed = typed + 1
    if typed > 1000 then return q.allowed.c and "c" or "n" end
  end
  repeat
    local ok, char = pcall(vim.fn.getcharstr)
    if not ok then char = "\3" end -- Ctrl+C can come as an interrupt
    local down = char == "j" or char == vim.keycode("<ScrollWheelDown>")
    local up = char == "k" or char == vim.keycode("<ScrollWheelUp>")
    if char == "\3" and q.allowed.c then return "c" end
    if q.allowed[char:lower()] then return char:lower() end
    -- Only as far as the list goes: the last line stays at the bottom
    local info = vim.fn.getwininfo(q.win)[1]
    if down and info.botline < vim.api.nvim_buf_line_count(q.buf) or up and info.topline > 1 then
      vim.api.nvim_win_call(q.win, function() vim.cmd.normal({ down and "\5" or "\25", bang = true }) end)
      vim.cmd.redraw()
    end
  until false
end

local function close(q)
  for _, b in ipairs({ q.buf, q.dim_buf }) do
    if vim.api.nvim_buf_is_valid(b) then vim.api.nvim_buf_delete(b, { force = true }) end
  end
  vim.cmd.redraw()
end

setmetatable(M, { __call = function(_, opts)
  local q = open()
  show(q, opts)
  local answer = key(q)
  close(q)
  return answer
end })

-- items: { lines = { ... }, name = "the file" }. The top item is highlighted, and answer(item, key) acts on it: y or n
-- for it alone, a or d for it and every one after. It returns false to stop (a file that couldn't be saved). Any other
-- key stops, and steps returns false, leaving the items not yet answered as they were
---@param items { lines: string[], name: string }[]
function M.steps(items, opts)
  local q = open()
  local rest = vim.list_slice(items)
  local stopped = false
  while #rest > 0 and not stopped do
    local lines = {}
    for _, item in ipairs(rest) do vim.list_extend(lines, item.lines) end
    local top = #rest[1].lines
    show(q, { title = opts.title(rest[1], #items - #rest + 1, #items), lines = lines, keys = opts.keys(#rest, rest[1]),
      colour = function(buf, n)
        if opts.colour then opts.colour(buf, n, lines) end
        for i = 1, top do vim.api.nvim_buf_set_extmark(buf, n, i - 1, 0, { line_hl_group = "PmenuSel", priority = 10 }) end
      end })
    local k = key(q)
    if k == "a" or k == "d" then
      for _, item in ipairs(rest) do
        if opts.answer(item, k == "a" and "y" or "n") == false then stopped = true break end
      end
      rest = {}
    elseif k == "y" or k == "n" then
      if opts.answer(rest[1], k) == false then stopped = true else table.remove(rest, 1) end
    else
      stopped = true
    end
  end
  close(q)
  return not stopped
end

return M
