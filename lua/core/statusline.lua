-- The statusline, in base46's St_ colours. While tmux's own bar is hidden (set -g status off), it
-- shows tmux's window list and session name. Icons are written as
-- \u{...} codes, with the icon in a comment beside them, since some editors and tools show nerd font icons as blanks

-- The buffer of the window the statusline is drawn for
local function stbufnr()
  return vim.api.nvim_win_get_buf(vim.g.statusline_winid or 0)
end

-- Each mode's name, and the part of its St_ highlight groups' names that's for the mode. Modes are looked up by
-- nvim's code for them, or by its first letter
local modes = {
  n = { "NORMAL", "Normal" }, nt = { "NTERMINAL", "NTerminal" }, t = { "TERMINAL", "Terminal" },
  v = { "VISUAL", "Visual" }, V = { "V-LINE", "Visual" }, ["\22"] = { "V-BLOCK", "Visual" }, -- Ctrl+V
  s = { "SELECT", "Select" }, S = { "S-LINE", "Select" }, ["\19"] = { "S-BLOCK", "Select" }, -- Ctrl+S
  i = { "INSERT", "Insert" }, R = { "REPLACE", "Replace" }, Rv = { "V-REPLACE", "Replace" },
  c = { "COMMAND", "Command" }, r = { "PROMPT", "Confirm" }, rm = { "MORE", "Confirm" }, ["!"] = { "SHELL", "Terminal" },
}
local function current_mode()
  local code = vim.api.nvim_get_mode().mode
  return modes[code] or modes[code:sub(1, 1)] or modes.n
end

-- The language server's progress message, empty while there's none
local lsp_msg = ""
local spinners = { "\u{F0A9E}", "\u{F0A9F}", "\u{F0AA0}", "\u{F0AA1}", "\u{F0AA2}", "\u{F0AA3}", "\u{F0AA4}", "\u{F0AA5}" } -- A circle filling up
vim.api.nvim_create_autocmd("LspProgress", {
  callback = function(args)
    local data = args.data.params.value
    local percent = data.percentage
    local progress = percent and ("%s %d%% "):format(spinners[math.min(8, math.floor(percent / 12.5) + 1)], percent) or ""
    local count = (data.message or ""):match("^%d+/%d+") or "" -- Files done, of how many
    lsp_msg = data.kind == "end" and "" or (progress .. (data.title or "") .. " " .. count):gsub("%%", "%%%%")
    vim.cmd.redrawstatus()
  end,
})

local function narrower(cols)
  return vim.o.columns < cols
end

-- Number of columns to trigger narrow mode
local function narrow()
  return narrower(120)
end

-- The folder the file is in, without the folders above it
local function filepath(relative)
  relative = relative or vim.fn.expand("%:.") -- filepath relative to cwd
  local path = vim.fn.fnamemodify(relative, ":h") -- path without file
  while #path > 0 do
    local shorter = path:gsub("^%/?([^/]+)/", "")
    if #shorter == #path then break end
    path = shorter
  end
  if path == "." then
    return ""
  end
  return path
end

-- Get the highlight group string for the current mode
-- E.g blue if normal, purple if insert etc
local function mode_hl(variant)
  return "%#St_" .. current_mode()[2] .. "Mode" .. (variant or "") .. "#"
end

-- The current mode's colour for text, with the bar's own background
local mode_fg_groups = {}
vim.api.nvim_create_autocmd("ColorScheme", { callback = function() mode_fg_groups = {} end })
local function mode_fg()
  local name = "St_" .. current_mode()[2] .. "ModeFg"
  if not mode_fg_groups[name] then
    local text = vim.api.nvim_get_hl(0, { name = name:gsub("Fg$", "Text"), link = false })
    vim.api.nvim_set_hl(0, name, { fg = text.fg })
    mode_fg_groups[name] = true
  end
  return "%#" .. name .. "#"
end

local M = {
  order = {}, -- Which modules are shown, and in what order (lua/statusline.lua)
  modules = {}, -- Draws each one
}

local zoom_icon = "\u{F0293}" -- 󰊓

-- The parts of the statusline that are measured below (to place the window list) are drawn more than once per
-- statusline. Their widths are kept for the rest of the statusline they were measured in, counted by `draw`
local draw = 0

-- The mode, between two solid blocks
local function mode_block()
  if vim.api.nvim_get_current_win() ~= vim.g.statusline_winid then
    return ""
  end
  local m = current_mode()
  return "%#St_" .. m[2] .. "ModeSep#\u{2588}%#St_" .. m[2] .. "Mode#" .. "\u{E7C5}" .. " " -- 
    .. "%#St_" .. m[2] .. "ModeText#" .. " " .. m[1] .. "%#St_sep_r#\u{2588} %#ST_EmptySpace#"
end

-- The mode block ends in a separator drawn in the colour of the shading behind the mode name, which transparency
-- clears, so the separator is left out then
local function mode_text()
  local text = mode_block()
  if vim.g.transparent then
    text = text:gsub("%%#St_sep_r#([^%%]*)", function(s) return string.rep(" ", vim.api.nvim_strwidth(s)) end)
  end
  return text
end

-- The first module in `order`, so each statusline starts a new draw
M.modules.mode_clear = function()
  draw = draw + 1
  return mode_text()
end

M.modules.lsp_msg = function()
  return "%#St_LspMsg#" .. (narrow() and "" or lsp_msg)
end

-- The file modified icon indicator
M.modules.modified = function()
  if vim.bo.modified then
    return mode_hl("Sep") .. "\u{F044} " .. "%#Comment#" -- 
  end
  return ""
end

-- While the language server's progress message shows, the window list and modules in M.flexible are left out for its
-- room. It's short-lived, so the widths kept to stop things moving (crowded, the reserve) aren't changed by it
local function lsp_showing()
  return not narrow() and lsp_msg ~= ""
end

-- How much "tmux" has left out so its window names fit, set by "tmux": 1 is git, 2 adds the language server and Copilot
local crowded, crowded_columns = 0, ""

-- Copilot attached icon
M.modules.copilot = function()
  if narrower(130) or crowded >= 2 then
    return ""
  end
  if vim.lsp.get_clients({ name = "copilot", bufnr = vim.api.nvim_get_current_buf() })[1] then
    return "%#St_Lsp# \u{EC1E}  " -- 
  end
  return ""
end

-- More concise, line number: column number,
M.modules.cursor = function()
  -- The module before ends in a space. The column is padded after it, so the gap to its left stays one space
  local text = "%#Comment#"
  local line = vim.api.nvim_win_get_cursor(0)[1]
  local col = vim.api.nvim_win_get_cursor(0)[2] + 1
  if not vim.opt_local.number:get() then
    text = text .. string.format("%3d:", line)
  end
  return text .. string.format("%-3d ", col)
end

-- percentage through file / total lines
M.modules.progress = function()
  if narrow() then
    return ""
  end
  local current_line = vim.api.nvim_win_get_cursor(0)[1]
  local total_lines = vim.api.nvim_buf_line_count(0)
  local percentage = math.floor((current_line / total_lines) * 100)

  local text = " %#St_ft#"
  if current_line == 1 then
    text = text .. "Top"
  elseif current_line == total_lines then
    text = text .. "Bot"
  else
    text = text .. string.format("%2d", percentage) .. "%%" -- Three wide, like Top and Bot, so nothing beside it moves
  end
  return text .. string.format("/%d ", total_lines)
end

-- The quickfix window shows this statusline too, instead of nvim's own for it
vim.g.qf_disable_statusline = 1

-- The file's icon and name, and the path to shorten. An oil folder shows like a file, its name after its
-- parent's, rather than as oil:///home/…
local function file_and_path()
  local win = vim.g.statusline_winid or vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  -- A terminal's name would be its shell's path (term://…//123:/bin/zsh)
  if vim.bo[buf].buftype == "terminal" then
    return { "\u{F489}", vim.bo[buf].filetype == "fzf" and "Search" or "Terminal" }, "" -- 
  end
  -- The quickfix list, with the search or command that filled it ()
  if vim.bo[buf].buftype == "quickfix" then
    local loclist = vim.fn.getwininfo(win)[1].loclist == 1
    local title = (vim.w[win].quickfix_title or ""):gsub("^:", "")
    return { "\u{F0CA}", (loclist and "Location list" or "Quickfix") .. (title ~= "" and "  " .. title or "") }, ""
  end
  if vim.bo.filetype ~= "oil" then
    local full = vim.api.nvim_buf_get_name(stbufnr())
    local name = vim.fs.basename(full)
    if name == "" then return { "\u{F021A}", "Empty" } end
    local icon = require("nvim-web-devicons").get_icon(name) or "\u{F021A}"
    if vim.bo[buf].filetype == "gitsigns-blame" then return { "\u{E702}", "Blame" }, "" end
    -- A plugin's buffer named by a URI (gitsigns://…, the old version Space o shows) shows the file's name alone
    if full:match("^%a[%w+.-]*://") then return { icon, name }, "" end
    return { icon, name }
  end
  local dir = vim.fn.fnamemodify(require("oil").get_current_dir() or "", ":~:."):gsub("/$", "")
  if dir == "" or dir == "." then return { "", vim.fn.fnamemodify(vim.fn.getcwd(), ":t") .. "/" }, "" end
  return { "", vim.fn.fnamemodify(dir, ":t") .. "/" }, dir
end

-- Filename and type icon (colored if modified)
M.modules.file = function()
  local x = file_and_path()
  local hi = vim.bo.modified and mode_hl("Sep") or "%#St_Normal#"
  return hi .. x[1] .. " " .. x[2] .. " " .. "%#Comment#"
end

-- The file's icon, its folder dimmed, then its name (the name alone when narrow)
M.modules.filefilepath = function()
  if narrow() then
    return M.modules.file()
  end
  local file, relative = file_and_path()
  local path = filepath(relative)
  if path ~= "" then
    path = path .. "/"
  end
  local hi_file = vim.bo.modified and mode_hl("Sep") or "%#St_Normal#"
  return "%#Comment#" .. file[1] .. " " .. path .. hi_file .. file[2] .. " %#Comment#"
end

-- Kier wanted a clock. It's redrawn on each new minute, as nvim otherwise only redraws the statusline after input
local clock_timer = assert(vim.uv.new_timer())
clock_timer:start((60 - os.date("*t").sec) * 1000, 60000, vim.schedule_wrap(function()
  vim.cmd.redrawstatus()
end))
M.modules.clock = function()
  if narrower(125) then
    return ""
  end
  local time = tostring(os.date("%R")):gsub("^0", "") -- Remove leading zero
  return mode_hl() .. " \u{F43A} " .. time .. " " --  (follows the mode color)
end

-- Let you know when a macro's being recorded
M.modules.recording = function()
  if vim.fn.reg_recording() ~= "" then
    return "%#St_lspWarning# recording @" .. vim.fn.reg_recording() .. " %#Comment# "
  end
  return ""
end

M.modules.zoom = function()
  if vim.t.zoomed or vim.t.focus then
    return "%#St_lspWarning#" .. zoom_icon .. " zoomed %#Comment# "
  end
  return ""
end

-- Icons for toggles, in Comment's colour. St_Normal is a copy of Normal: the statusline is drawn with the current
-- window's winhighlight, and a popup (the theme picker) maps Normal to its own background
local function own_hls()
  vim.api.nvim_set_hl(0, "St_ToggledOff", { fg = vim.api.nvim_get_hl(0, { name = "Comment", link = false }).fg })
  vim.api.nvim_set_hl(0, "St_Normal", vim.api.nvim_get_hl(0, { name = "Normal", link = false }) --[[@as vim.api.keyset.highlight]])
end
own_hls()
-- VimEnter too: toggles.lua clears Normal's background for transparency after this file loads
vim.api.nvim_create_autocmd({ "ColorScheme", "VimEnter" }, { callback = own_hls })

local function toggle_icon(on, icon)
  return on and ("%#St_ToggledOff#" .. icon .. " %#Comment#") or ""
end
M.modules.diagnostics_off = function() return toggle_icon(not vim.diagnostic.is_enabled(), "\u{F0208}") end -- 󰈈
M.modules.transparent = function() return toggle_icon(vim.g.transparent, "\u{F05C9}") end -- 󰗉
M.modules.light = function() return toggle_icon(vim.g.dark_theme, "\u{F05A8}") end -- 󰖨
M.modules.notepad = function() return toggle_icon(vim.g.Notepad, "\u{F0219}") end -- 󰈙
-- The global value, which <leader>un sets. Notepad mode hides numbers itself
M.modules.numbers_off = function() return toggle_icon(not (vim.go.number or vim.g.Notepad), "\u{F03A0}") end -- 󰎠

-- How many diagnostics there are of each kind, left out while they're hidden
local diagnostic_icons = {
  { "ERROR", "%#St_lspError#\u{F057} " }, -- 
  { "WARN", "%#St_lspWarning#\u{F071} " }, -- 
  { "HINT", "%#St_lspHints#\u{F06E9} " }, -- 󰛩
  { "INFO", "%#St_lspInfo#\u{F02FC} " }, -- 󰋼
}
M.modules.diagnostics = function()
  if not vim.diagnostic.is_enabled() then return "" end
  local text, counts = " ", vim.diagnostic.count(stbufnr())
  for _, item in ipairs(diagnostic_icons) do
    local count = counts[vim.diagnostic.severity[item[1]]]
    if count then text = text .. item[2] .. count .. " " end
  end
  return text
end

-- The language server's name
M.modules.lsp = function()
  if narrower(130) or crowded >= 2 then
    return ""
  end
  for _, client in ipairs(vim.lsp.get_clients()) do
    if client.attached_buffers[stbufnr()] and client.name ~= "copilot" then
      return " %#St_Lsp#" .. client.name .. " "
    end
  end
  return ""
end

-- The branch, and the counts of added, changed and removed lines in their colours
M.modules.git = function()
  if narrow() or crowded >= 1 then
    return ""
  end
  local buf = stbufnr()
  if not vim.b[buf].gitsigns_head or vim.b[buf].gitsigns_git_status then
    return ""
  end
  local status = vim.b[buf].gitsigns_status_dict
  local function count(n, hl, icon)
    return (n and n ~= 0) and (hl .. " " .. icon .. " " .. n) or ""
  end
  return "%#Comment#" .. "\u{EA68} " .. status.head .. " " .. count(status.added, "%#St_Lsp#", "\u{EADC}") --  
    --  
    .. count(status.changed, "%#St_lspWarning#", "\u{F459}") .. count(status.removed, "%#St_lspError#", "\u{EADF}")
end

-- tmux is asked in the background, at most once a second while the statusline is drawn, and the statusline is drawn
-- again when the answer is different. The first answer is waited for, so the first statusline is already right
local function tmux_cached(args, parse)
  local value, asked_at, asking, stale
  local cache = {}
  function cache.get()
    if value == nil then
      value, asked_at = parse(vim.system(args, { text = true }):wait()), os.time()
    elseif asked_at ~= os.time() and not asking then
      asking, stale = true, false
      vim.system(args, { text = true }, vim.schedule_wrap(function(result)
        asking, asked_at = false, os.time()
        -- Reset while tmux was being asked: the answer may be from before the change
        if stale then asked_at = nil end
        local new = parse(result)
        if not vim.deep_equal(new, value) or stale then
          value = new
          vim.cmd.redrawstatus()
        end
      end))
    end
    return value
  end
  -- Asked again on the next draw
  function cache.reset()
    asked_at = nil
    stale = asking
  end
  return cache
end

-- Whether tmux shows its own status bar, when the tmux modules hide, and the
-- session name while more than one session exists
local tmux_state = tmux_cached({
  "tmux", "display-message", "-p", "-t", vim.env.TMUX_PANE or "", "#{status}|#{?@sessions,#{E:@sessions},#{server_sessions}}|#S",
}, function(result)
  local status, sessions, name = (result.stdout or ""):match("^(%a+)|(%d+)|(.-)%s*$")
  if result.code ~= 0 or not status then return {} end
  return { bar = status ~= "off", session = tonumber(sessions) > 1 and name or nil }
end)

-- The windows, each { active, "index:name" }. The floating panes' icon and the zoom icon show only
-- for the active window, in that order, matching tmux's own window-status-current-format (window-status-format never has them)
local tmux_windows = tmux_cached({
  "tmux", "list-windows", "-F",
  "#{window_active}|#I:#W#{?#{&&:#{window_active},#{E:@toggle-floats-status}}, #{E:@toggle-floats-status},}"
    .. "#{?#{&&:#{window_active},#{window_zoomed_flag}}, " .. zoom_icon .. ",}",
}, function(result)
  local windows = {}
  if result.code ~= 0 or (result.stdout or ""):find("not ready", 1, true) then return windows end
  for line in result.stdout:gmatch("[^\r\n]+") do
    table.insert(windows, { line:sub(1, 1) == "1", line:sub(3) })
  end
  return windows
end)

local function tmux_changed()
  tmux_state.reset()
  tmux_windows.reset()
  vim.cmd.redrawstatus()
end
if vim.env.TMUX then
  vim.api.nvim_create_autocmd({ "WinEnter", "FocusGained", "VimResized" }, { callback = tmux_changed })
end

-- A tmux config that shows and hides its bar as it goes can run `wait-for -S tmux-status` after each change, so the
-- statusline updates straight away instead of at the next window change or focus
if vim.env.TMUX then
  local waiter, exiting = nil, false
  local function wait()
    waiter = vim.system({ "tmux", "wait-for", "tmux-status" }, {}, function(result)
      if exiting or result.code ~= 0 then return end -- tmux has gone
      wait()
      vim.schedule(tmux_changed)
    end)
  end
  wait()
  vim.api.nvim_create_autocmd("VimLeavePre", {
    callback = function()
      exiting = true
      if waiter then waiter:kill("sigterm") end
    end,
  })
end

-- A click goes to the window, Ctrl+click swaps it with this one, and Alt+click moves this one to its place (after it if
-- it's to the right, before it if to the left)
_G.StatuslineTmuxClick = function(minwid, _, _, mods)
  if mods:find("[am]") then
    -- Swaps with each window on the way, sent to tmux as one command list so the bar is drawn once
    local session = vim.trim(vim.fn.system({ "tmux", "display", "-p", "#{session_name}" }))
    local list = vim.fn.systemlist({ "tmux", "list-windows", "-F", "#{window_active} #{window_index}" })
    local indexes, from, to = {}, nil, nil
    for i, line in ipairs(list) do
      local active, index = line:match("^(%d) (%d+)$")
      indexes[i] = index
      if active == "1" then from = i end
      if tonumber(index) == minwid then to = i end
    end
    local args = {}
    if from and to and from ~= to then
      local step = to > from and 1 or -1
      for i = from, to - step, step do
        vim.list_extend(args, { "swap-window", "-d", "-s", "=" .. session .. ":" .. indexes[i],
          "-t", "=" .. session .. ":" .. indexes[i + step], ";" })
      end
      vim.fn.system(vim.list_extend({ "tmux" }, args))
    end
    tmux_windows.reset()
    vim.cmd.redrawstatus()
  elseif mods:find("c") then
    local session = vim.trim(vim.fn.system({ "tmux", "display", "-p", "#{session_name}:#{window_index}" }))
    vim.fn.system({ "tmux", "swap-window", "-d", "-s", "=" .. session, "-t", "=" .. session:gsub(":%d+$", "") .. ":" .. minwid })
    -- nvim stays in its window, so nothing else redraws the list
    tmux_windows.reset()
    vim.cmd.redrawstatus()
  else
    vim.fn.system({ "tmux", "select-window", "-t", tostring(minwid) })
  end
end

-- Rendered display width of a statusline string (ignores %#Group# highlight codes)
local function stl_width(str)
  if str == "" then
    return 0
  end
  return vim.api.nvim_eval_statusline(str, {}).width
end

-- Keeps fn's result for the rest of this draw, separately for each value of `crowded`, which changes what's drawn
local function per_draw(fn)
  local kept = {}
  return function()
    local key = draw .. ":" .. crowded
    if kept.key ~= key then kept.key, kept.value = key, fn() end
    return kept.value
  end
end

-- Width of everything the statusline draws to the left of "tmux"
local width_before_tmux = per_draw(function()
  return stl_width(table.concat({
    mode_text(), M.modules.filefilepath(), M.modules.modified(), M.modules.diagnostics(),
    M.modules.git(), M.modules.recording(), M.modules.lsp_msg(),
  }))
end)

-- Modules after the "%=" whose width changes all the time (lua/local can add one). They aren't measured. Each keeps
-- room for the most it has needed at this screen width with M.reserve(width), and the window list moves off centre
-- only as far as it takes to leave that room, so it stays put as they change
M.flexible = {}
local reserved, reserved_columns = 0, 0
local function flexible_room()
  if reserved_columns ~= vim.o.columns then
    reserved, reserved_columns = 0, vim.o.columns
  end
  return reserved
end
function M.reserve(width)
  if width > flexible_room() then
    reserved = width
    vim.schedule(function() vim.cmd.redrawstatus() end) -- The window list, drawn before, moves over
  end
end

-- Width of everything the statusline draws after the "%=" that follows "tmux", leaving out M.flexible
local width_after_tmux = per_draw(function()
  local texts, after = {}, false
  for _, name in ipairs(M.order) do
    if after and not M.flexible[name] then
      local ok, text = pcall(M.modules[name])
      if ok and type(text) == "string" then table.insert(texts, text) end
    elseif name == "%=" then
      after = true
    end
  end
  return stl_width(table.concat(texts))
end)

-- A window's number and its icon (the first character of its name, if it isn't plain text), for a crowded bar
local function compact_window(content)
  local index, rest = content:match("^(%d+):(.*)$")
  if not index then
    return content
  end
  local first = vim.fn.strcharpart(rest, 0, 1)
  local icon = first:byte() and first:byte() >= 0x80 and first or ""
  local zoom = rest:find(zoom_icon, 1, true) and (" " .. zoom_icon) or ""
  return index .. ":" .. icon .. zoom
end

-- The room the window list took in this draw, for M.flexible's modules after it
local tmux_width = { draw = 0, width = 0 }

local function window_list()
  if narrower(100) or lsp_showing() then
    return ""
  end
  if not vim.env.TMUX or tmux_state.get().bar then
    return ""
  end
  -- Match tmux's own @auto_hide_single_window behaviour: don't bother
  -- showing a window list when there's nothing to switch between
  local windows = tmux_windows.get()
  if #windows <= 1 then
    return ""
  end

  -- Each window's own (highlighted) leading and trailing space, and a plain space between them, as in tmux's
  -- window-status-separator
  local active_hl = mode_fg()
  local function styled(active, text, index)
    local entry = (active and active_hl or "%#Comment#") .. " " .. text .. " " .. "%#St_Normal#"
    return index and ("%" .. index .. "@v:lua.StatuslineTmuxClick@" .. entry .. "%X") or entry
  end
  local full, compact = {}, {}
  for _, window in ipairs(windows) do
    local index = window[2]:match("^(%d+):")
    table.insert(full, styled(window[1], window[2], index))
    table.insert(compact, styled(window[1], compact_window(window[2]), index))
  end
  local list, list_compact = table.concat(full, " "), table.concat(compact, " ")
  local list_width = stl_width(list)

  -- To keep the names centred, git and then the language server and Copilot are left out. Then the names shrink to
  -- numbers and icons, and only when those still don't fit centred do they move left
  local function fits(width)
    local start = math.floor((vim.o.columns - width) / 2)
    return width_before_tmux() + 1 <= start and start + width + width_after_tmux() + flexible_room() + 1 <= vim.o.columns
  end
  -- What's left out stays out until the screen width or the windows change, so it doesn't come and go with the
  -- subtitles. The names shrink only while they don't fit, so they come back once they do
  local was_crowded = crowded
  local key = vim.o.columns .. list
  if crowded_columns ~= key then crowded, crowded_columns = 0, key end
  while not fits(list_width) and crowded < 2 do
    crowded = crowded + 1
  end
  local shown, shown_width = list, list_width
  if not fits(list_width) then shown, shown_width = list_compact, stl_width(list_compact) end
  if crowded ~= was_crowded then
    vim.schedule(function() vim.cmd.redrawstatus() end) -- Modules drawn before this change
  end

  -- Center on the full screen width (like tmux's own centered status bar)
  -- instead of just between the surrounding statusline sections, which are
  -- rarely the same width as each other.
  -- Moved left, as far as the left side, while it would run into the right side (M.flexible's modules give way first)
  local before = width_before_tmux()
  local target_start = math.floor((vim.o.columns - shown_width) / 2)
  local room = vim.o.columns - before - shown_width - width_after_tmux() - flexible_room() - 1
  local pad = math.max(0, math.min(target_start - before, room))
  tmux_width.width = pad + shown_width
  return "%#St_Normal#" .. string.rep(" ", pad) .. shown
end

M.modules.tmux = function()
  tmux_width = { draw = draw, width = 0 }
  return window_list()
end

-- tmux's session indicator (status-right in tmux.conf): tmux hides its own bar
-- in nvim, so show the session name here while more than one session exists.
-- Dim, like the inactive windows in the "tmux" module
M.modules.tmux_session = function()
  if not vim.env.TMUX then
    return ""
  end
  local state = tmux_state.get()
  if state.bar or not state.session then
    return ""
  end
  return "%#Comment#%@v:lua.StatuslineTmuxSession@ " .. state.session .. " %X"
end

-- Clicking the session name goes to the next session (lua/local can replace this)
_G.StatuslineTmuxSession = function()
  vim.system({ "tmux", "switch-client", "-n" })
end

-- For M.flexible's modules: the width of statusline text, the room everything else takes in this draw, and whether
-- they should stay hidden (tmux shows its own bar, or the language server's message needs the room)
M.width = stl_width
function M.others_width()
  return width_before_tmux() + (tmux_width.draw == draw and tmux_width.width or 0) + width_after_tmux()
end
function M.hidden()
  return (vim.env.TMUX and tmux_state.get().bar) or lsp_showing()
end

function M.draw()
  local out = {}
  for _, name in ipairs(M.order) do table.insert(out, name == "%=" and name or M.modules[name]()) end
  return table.concat(out)
end
vim.o.statusline = "%!v:lua.require'core.statusline'.draw()"

return M
