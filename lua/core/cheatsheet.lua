-- <leader><leader> shows the keys this config sets (those with a description) by section, in a grid
-- you can move around and scroll. n shows nvim's own keys worth knowing instead, c useful : commands (where K or Enter
-- opens the line's help), / searches all keys, m marks the line under the cursor yellow (or unmarks it), and q or Esc
-- closes it. Keys with a description that aren't listed in `sections` show under Other
local M = {}
local state = require("core.state")

-- Lines marked with m, as "page key": true or false, kept only where they differ from `replaces`
local marks_file = vim.fn.stdpath("state") .. "/cheatsheet-marks.json"

local sections = {
  { "Search", { "<leader>i", "<leader>f", "<leader>b", "<leader>g", "<leader>*", "<leader>'", "<leader>s", "<leader>d",
    "<leader>K", "<leader>M", "<leader><leader>" } },
  { "Code", { "gd", "gr", "gI", "gy", "K", "cd", "<leader>c", "<leader>=", "<leader>o", "gb", "<M-l>", "<M-]>", "<M-[>" } },
  { "Files and buffers", { "-", "<leader>a", "<leader>x", "<leader>q", "<CR>", "<C-g>", "\\",
    "<leader>r", "<leader>R", "<leader>G", "<leader>m", "<leader>Q" } },
  { "Editing", { "<leader>/", "ig", "yc", "C", "<M-j>", "<M-k>", "I", "A", "<leader>y", "<leader>p", "<M-q>" } },
  { "Windows", { "<leader>h", "<leader>v", "<leader>w", "<C-h>", "{", "(" } },
  { "Toggles", { "<leader>z", "<leader>k", "<leader>uC", "<leader>ub", "<leader>ut", "<leader>un", "<leader>ud",
    "<leader>n" } },
}

-- The icon each toggle shows in the statusline while it's on (or, for diagnostics and numbers, off)
local toggle_icons = {
  ["<leader>ub"] = "\u{F05A8}", -- 󰖨
  ["<leader>ut"] = "\u{F05C9}", -- 󰗉
  ["<leader>un"] = "\u{F03A0}", -- 󰎠
  ["<leader>ud"] = "\u{F0208}", -- 󰈈
  ["<leader>n"] = "\u{F0219}", -- 󰈙
  ["<leader>z"] = "\u{F0293}", -- 󰊓
  ["<leader>k"] = "\u{F0293}", -- 󰊓
}

-- How a key shows when the mapping alone would read oddly. `also` are keys the line covers too
local display = {
  ig = { "vig / yig", "Select / copy whole file" },
  ["<C-h>"] = { "<C-hjkl>", "Go to window or pane" },
  ["<leader>s"] = { "<leader>s / S", "Symbols in file / project", also = "<leader>S" },
  ["<leader>d"] = { "<leader>d / D", "Diagnostics: file / opened", also = "<leader>D" },
  ["<leader>/"] = { "<leader>/", "Comment line / selection" },
  ["{"] = { "{ / }", "Scroll up / down centered", also = "}" },
  ["("] = { "( / )", "Previous / next paragraph", also = ")" },
}

-- Keys left off the sheet, as <leader>y already says what they do
local hidden = { ["<leader>Y"] = true }

-- Keys that do something else in nvim itself, or do what another key does there (macros are on q), marked yellow until
-- m unmarks them
local replaces = {
  ["{"] = true, ["("] = true, C = true, U = true, ["<CR>"] = true, ["-"] = true, ["<M-q>"] = true,
}

-- The :help tag of a line on the commands page, where the line's own command isn't one
local help_tags = {
  [":%s/old/new/g"] = ":s", [":s/old/new/g"] = ":s", [":%s//new/g"] = ":s", [":%!jq ."] = ":range!", [":r !date"] = ":r!",
  [":cdo s/old/new/g | update"] = ":cdo", [":%bd | e#"] = ":bd", [":sort / :sort u"] = ":sort",
  [":let &makeprg='idf.py build'"] = "'makeprg'", [":copen / :cclose"] = ":copen", [":diffthis / :diffoff"] = ":diffthis",
  [":help index"] = "index", [":let @a=@q"] = ":let-@",
  [":checkhealth vim.lsp"] = ":checkhealth", [":verbose map key"] = ":verbose",
}

-- Built into nvim, shown with n. Left out: what everyone knows (marks, *, gv), and what this config has its own key for
-- (gc is <leader>/, gO is <leader>s)
local builtin = {
  { "Multicursor", {
    { "Q", "add / remove a cursor" }, { "{Visual}Q", "a cursor on each line" }, { "zq*", "cursors on every match" },
    { "q=", "motions move every cursor" }, { "]C", "next cursor" }, { "<C-l>", "end multicursor" },
    { "gQ", "restore cursors" },
  } },
  { "General", {
    { "<C-w> d", "diagnostic under cursor" },
    { "]d / [d", "next / previous diagnostic" },
    { "gq", "wrap to 'textwidth'" }, { "ZR", "restart nvim, keep session" },
    { "g;", "last change" }, { "za / zR", "open or close fold / open all" },
  } },
  { "Completion", {
    { "<C-n> / <C-p>", "pick completion" }, { "<C-y>", "accept completion" },
    { "<C-e>", "close completion, keep text" }, { "<Tab> / <S-Tab>", "next / previous snippet field" },
    { "<C-x> <C-f>", "complete a file path" },
  } },
  { "In search windows", {
    { "<C-u>", "clear query" }, { "<S-Up/Down>", "scroll preview" }, { "<F2>", "fullscreen" },
    { "<F4>", "hide preview" }, { "<C-q>", "all to quickfix" }, { "<F1>", "all keys" },
  } },
  { "In folders (oil)", {
    { "h / l", "up a folder / open" }, { "-", "back to the file" }, { "g.", "dotfiles" }, { "<CR>", "apply folder changes" },
    { "g?", "all keys" },
  } },
}

-- : commands worth knowing, shown with c
local commands = {
  { "Replace", {
    { ":%s/old/new/g", "replace in the file (gc: ask each time)" }, { ":s/old/new/g", "replace in the line or selection" },
    { ":%s//new/g", "replace the last search (* first)" },
    { ":grep text", "search the project into quickfix" },
    { ":cdo s/old/new/g | update", "replace and save at each quickfix match" },
  } },
  { "Lines", {
    { ":g/text/d", "delete lines containing text" }, { ":v/text/d", "delete lines without text" },
    { ":g/text/norm A;", "run keys on lines containing text" }, { ":norm A;", "run keys on each selected line" },
    { ":%norm .", "repeat the last change on every line" },
    { ":let @a=@q", "move recorded macro to @a" },
    { ":sort / :sort u", "sort lines / and drop repeats" }, { ":%!jq .", "pipe the file through a command" },
    { ":r !date", "insert a command's output" }, { ":earlier 10m", "the file 10 minutes ago (:later undoes)" },
    { ":Undotree", "the undo history as a tree" },
  } },
  { "Files and buffers", {
    { ":e!", "reload the file, dropping changes" }, { ":saveas name", "save as a new file and edit that" },
    { ":%bd | e#", "close every other buffer" }, { ":cd %:h", "make this file's folder nvim's folder" },
    { ":bufdo cmd", "run a command in every buffer" },
  } },
  { "Windows", {
    { ":only", "close every other window" }, { ":diffthis / :diffoff", "compare two windows / stop" },
  } },
  { "Building", {
    { ":compiler tsc", "make :make use tsc (or gcc…)" },
    { ":let &makeprg='idf.py build'", "or set the command :make runs" },
    { ":make", "run it, errors into quickfix" },
    { ":copen / :cclose", "show / hide the quickfix list" },
  } },
  { "Tools", {
    { ":packupdate", "update plugins (:w applies)" },
    { ":lsp restart", "restart the language servers" },
    { ":checkhealth vim.lsp", "servers, and clangd's compiler" }, { ":Mason", "install language servers" },
    { ":Copilot disable", "Copilot off until nvim restarts" }, { ":TSInstall lang", "highlighting for a language" },
    { ":Inspect", "highlight groups at the cursor" }, { ":verbose map key", "what a key does, where it's set" },
    { ":checkhealth", "check nvim and plugins" },
    { ":help index", "every built-in key, by mode" },
    { ":Man tmux", "man page in nvim (gO: outline)" },
  } },
}

-- Puts a key in a section (for lua/local). shown is how it's written there, as in `display`
function M.add(section, lhs, shown)
  for _, s in ipairs(sections) do
    if s[1] == section then table.insert(s[2], lhs) end
  end
  display[lhs] = shown
end

-- nvim lists keys as <Space>f and <C-H>, written here as <leader>f and <C-h>
local function short(lhs)
  return (lhs:gsub("^ ", "<leader>"):gsub("<Space>", "<leader>"):gsub("<C%-(%u)>", function(c)
    return "<C-" .. c:lower() .. ">"
  end))
end

-- Collects { section, { { lhs, desc, icon, replaces = … } } } for a page: this config's keys from the keymaps that are
-- set now (page "keys", or nil), nvim's own ("nvim") or commands ("commands")
function M.collect(page)
  if page == "commands" then return vim.tbl_map(function(g) return { g[1], g[2], commands = true } end, commands) end
  if page == "nvim" then return builtin end
  local descs, taken = {}, vim.deepcopy(hidden)
  for _, mode in ipairs({ "n", "x", "i" }) do
    -- The first mode's description is kept, but a key of the buffer's own replaces the global one
    for i, maps in ipairs({ vim.api.nvim_get_keymap(mode), vim.api.nvim_buf_get_keymap(0, mode) }) do
      for _, map in ipairs(maps) do
        local lhs = short(map.lhs:gsub(vim.g.mapleader, "<leader>"))
        if map.desc and (not descs[lhs] or i == 2) then descs[lhs] = map.desc end
      end
    end
  end
  local out = {}
  for _, section in ipairs(sections) do
    local keys = {}
    for _, lhs in ipairs(section[2]) do
      taken[lhs] = true
      local d = display[lhs]
      if d then
        taken[d.also or ""] = true
        table.insert(keys, { d[1], d[2], replaces = replaces[lhs] })
      elseif descs[lhs] then
        table.insert(keys, { lhs, descs[lhs], toggle_icons[lhs], replaces = replaces[lhs] })
      end
    end
    if #keys > 0 then table.insert(out, { section[1], keys }) end
  end
  local other = {}
  for lhs, desc in pairs(descs) do
    if not taken[lhs] and lhs:find("^<leader>") then table.insert(other, { lhs, desc }) end
  end
  table.sort(other, function(a, b) return a[1] < b[1] end)
  if #other > 0 then table.insert(out, { "Other", other }) end
  return out
end

-- Key names as they're pressed: Space f, Ctrl-h, Alt-l, Enter
function M.readable(key)
  return (key:gsub("<leader>", "Space "):gsub("<C%-(.-)>", "Ctrl-%1"):gsub("<M%-(.-)>", "Alt-%1")
    :gsub("<S%-(.-)>", "Shift-%1"):gsub("<CR>", "Enter"):gsub("<Tab>", "Tab"):gsub("<BS>", "Backspace"):gsub("<Esc>", "Esc"):gsub("<(F%d+)>", "%1"))
end

-- Lays the sections out in columns, top to bottom then left to right, and returns lines and highlights. Each column is
-- as wide as its own keys and descriptions, and the most columns that fit the width are used
local function layout(groups, width, page)
  local show_commands = page == "commands"
  local marks = state.read(marks_file)
  local max_desc = show_commands and 48 or 40
  local function key_text(k) return show_commands and k[1] or M.readable(k[1]) end
  local blocks = {}
  for _, g in ipairs(groups) do
    local block = { { title = g[1], hl = "Title" } }
    for _, k in ipairs(g[2]) do
      -- The help K or Enter opens for a command
      local target = g.commands and (help_tags[k[1]] or (":" .. (k[1]:match("^:%%?(%a+)") or k[1]:match("^:(%S+)"))))
      local id = page .. " " .. k[1]
      local marked = marks[id]
      if marked == nil then marked = k.replaces or false end
      table.insert(block, { key = key_text(k), desc = k[2], icon = k[3], id = id, default = k.replaces or false,
        marked = marked, target = target })
    end
    table.insert(block, {})
    table.insert(blocks, block)
  end
  -- Sections stay whole: the shortest height that fits them into n columns
  local function fill(limit)
    local cols = { {} }
    for _, block in ipairs(blocks) do
      if #cols[#cols] > 0 and #cols[#cols] + #block > limit then table.insert(cols, {}) end
      vim.list_extend(cols[#cols], block)
    end
    return cols
  end
  local function measure(col)
    local m = { key = 0, desc = 0, title = 0, icons = false }
    for _, item in ipairs(col) do
      if item.title then m.title = math.max(m.title, vim.fn.strdisplaywidth(item.title)) end
      if item.key then
        m.key = math.max(m.key, vim.fn.strdisplaywidth(item.key))
        m.desc = math.max(m.desc, math.min(vim.fn.strdisplaywidth(item.desc), max_desc))
        m.icons = m.icons or item.icon ~= nil
      end
    end
    m.gap = m.icons and 3 or 2 -- An icon sits in the gap, before the description
    m.width = math.max(m.title, m.key + m.gap + m.desc)
    return m
  end
  local tallest = 0
  for _, block in ipairs(blocks) do tallest = math.max(tallest, #block) end
  local cols, sizes
  -- Fewer columns, down to one you scroll through, rather than descriptions cut short
  for n = #blocks, 1, -1 do
    local limit = tallest
    while #fill(limit) > n do limit = limit + 1 end
    cols, sizes = fill(limit), {}
    local total = 1
    for i, col in ipairs(cols) do
      sizes[i] = measure(col)
      total = total + sizes[i].width + (i > 1 and 4 or 0)
    end
    if total <= width - 1 then break end
  end
  -- In one column that's still too wide, descriptions are cut off
  if #cols == 1 then sizes[1].desc = math.min(sizes[1].desc, math.max(10, width - 2 - sizes[1].key - sizes[1].gap)) end
  local height = 0
  for _, c in ipairs(cols) do height = math.max(height, #c) end
  -- cells[row] are the keys on that line, left to right
  local lines, hls, cells = {}, {}, {}
  for row = 1, height do
    cells[row] = {}
    local line = " "
    for c, column in ipairs(cols) do
      local item, m = column[row] or {}, sizes[c]
      local start = #line
      local cell = ""
      if item.title then
        cell = item.title
        table.insert(hls, { row - 1, start, start + #cell, item.hl })
      elseif item.key then
        local desc = item.desc
        if vim.fn.strdisplaywidth(desc) > m.desc then desc = vim.fn.strcharpart(desc, 0, m.desc - 1) .. "…" end
        local gap = m.icons and (" " .. (item.icon or " ") .. " ") or "  "
        cell = item.key .. string.rep(" ", m.key - vim.fn.strdisplaywidth(item.key)) .. gap .. desc
        table.insert(cells[row], vim.tbl_extend("force", item, { start = start, finish = start + #item.key }))
      end
      line = line .. cell
      if c < #cols then line = line .. string.rep(" ", m.width + 4 - vim.fn.strdisplaywidth(cell)) end
    end
    table.insert(lines, line)
  end
  table.insert(lines, "")
  local hint = ({
    keys = " n: nvim's own keys   c: commands   /: search keys   m: mark yellow",
    nvim = " n: this config's keys   c: commands   m: mark yellow",
    commands = " n: nvim's own keys   c: this config's keys   K or Enter: help for the line   m: mark yellow",
  })[page]
  table.insert(lines, hint)
  table.insert(hls, { #lines - 1, 0, #hint, "Comment" })
  return lines, hls, cells
end

-- page is "keys", "nvim" or "commands"
function M.open(page)
  local show_commands = page == "commands"
  local ns = vim.api.nvim_create_namespace("cheatsheet")
  local width = math.min(vim.o.columns - 4, 160)
  local lines, hls, cells = layout(M.collect(page), width, page)
  local text_w = 0
  for _, l in ipairs(lines) do text_w = math.max(text_w, vim.fn.strdisplaywidth(l)) end
  width = math.min(width, text_w + 1)
  local height = math.min(#lines, vim.o.lines - 4)
  local ok, colors = pcall(function() return require("base46").get_theme_tb("base_30") end)
  -- The theme's yellow (mixing the other keys' blue with orange came out grey)
  vim.api.nvim_set_hl(0, "CheatsheetReplaces", { fg = ok and colors.yellow or "Yellow" })
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].bufhidden = "wipe"
  for _, h in ipairs(hls) do
    vim.hl.range(buf, ns, h[4], { h[1], h[2] }, { h[1], h[3] })
  end
  local function paint(row, cell)
    cell.extmark = vim.api.nvim_buf_set_extmark(buf, ns, row - 1, cell.start, {
      id = cell.extmark, end_col = cell.finish, hl_group = cell.marked and "CheatsheetReplaces" or "Special",
    })
  end
  for row, list in ipairs(cells) do
    for _, cell in ipairs(list) do paint(row, cell) end
  end
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor", style = "minimal", title = ({ keys = " Keys ", nvim = " Neovim's keys ", commands = " Commands " })[page], title_pos = "center",
    width = width, height = height, row = math.floor((vim.o.lines - height) / 2) - 1,
    col = math.floor((vim.o.columns - width) / 2),
  })
  vim.wo[win].cursorline = true
  vim.w[win].popup = true -- See popups.lua
  local function key(lhs, fn) vim.keymap.set("n", lhs, fn, { buffer = buf, nowait = true }) end
  local function close() pcall(vim.api.nvim_win_close, win, true) end
  for _, lhs in ipairs({ "q", "<Esc>", "<leader><leader>" }) do key(lhs, close) end
  -- The key on the cursor's line, in the column the cursor is in
  local function under_cursor()
    local row, col = unpack(vim.api.nvim_win_get_cursor(win))
    local found
    for i, cell in ipairs(cells[row] or {}) do
      if i == 1 or cell.start <= col then found = cell end
    end
    return found, row
  end
  key("m", function()
    local cell, row = under_cursor()
    if not cell then return end
    cell.marked = not cell.marked
    paint(row, cell)
    local marks = state.read(marks_file)
    if cell.marked == cell.default then marks[cell.id] = nil else marks[cell.id] = cell.marked end
    state.write(marks_file, marks)
  end)
  -- n and c go to their page, and back to this config's keys from it
  key("n", function()
    close()
    M.open(page == "nvim" and "keys" or "nvim")
  end)
  key("c", function()
    close()
    M.open(show_commands and "keys" or "commands")
  end)
  if page == "keys" then
    key("/", function()
      close()
      require("search").fzf().keymaps()
    end)
  end
  -- The help for the command on the cursor's line, in the column the cursor is in
  local function show()
    local cell = under_cursor()
    local found = cell and cell.target
    if not found then return end
    close()
    if not pcall(vim.cmd.help, found) then vim.notify("No help for " .. found) end
  end
  if show_commands then
    key("K", show)
    key("<CR>", show)
  end
  -- Zooming the terminal changes its size, and the sheet is laid out again for it
  local group = vim.api.nvim_create_augroup("cheatsheet_resize", { clear = true })
  vim.api.nvim_create_autocmd("VimResized", {
    group = group,
    callback = function()
      if not vim.api.nvim_win_is_valid(win) then return true end
      close()
      M.open(page)
    end,
  })
end

return M
