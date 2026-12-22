-- The folders (lua/explorer.lua): what their keys do, the folder's path above it, git's letters after changed files, and
-- the changes not applied marked in the gutter
vim.g.loaded_nvim_dir_plugin = 1 -- nvim's own read-only folder listing

local function is_oil(buf) return vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].filetype == "oil" end

-- Keys that leave the folders (q, - back to the file, l on a file, Space w, Ctrl+W c or q, :q) first ask about changes not applied, while the
-- folder is still on screen: y applies them, d or n discards them, and c stays. Other ways out (a picker,
-- Ctrl+O) ask once the folder has gone (BufWinLeave below)
local function leaving(go)
  local folders = vim.tbl_filter(function(w) return is_oil(vim.api.nvim_win_get_buf(w)) end, vim.api.nvim_list_wins())
  local unsaved = vim.iter(vim.api.nvim_list_bufs()):any(function(b) return is_oil(b) and vim.bo[b].modified end)
  if #folders > 1 or not unsaved or require("oil.mutator").is_mutating() then return go() end
  require("core.unsaved").oil("ask", function(ok) if ok then vim.schedule(go) end end)
end

-- Whether a folder has changes to apply: an edit that changes nothing (an empty line, which oil ignores) doesn't count,
-- and a line oil can't read does. Worked out again only after an edit
local checked = {}
local function has_changes(buf)
  if not (is_oil(buf) and vim.bo[buf].modified) then return false end
  local tick = vim.b[buf].changedtick
  if not checked[buf] or checked[buf].tick ~= tick then
    local ok, diffs, errors = pcall(require("oil.mutator.parser").parse, buf)
    checked[buf] = { tick = tick, changes = not ok or #diffs > 0 or #errors > 0 }
  end
  return checked[buf].changes
end

-- The bar above a folder: its path, and while any folder has changes not applied (one left mid-move, say), a note
local function winbar()
  local buf = vim.api.nvim_win_get_buf(vim.g.statusline_winid)
  local dir = require("oil").get_current_dir(buf)
  local path = dir and vim.fn.fnamemodify(dir, ":~") or vim.api.nvim_buf_get_name(buf)
  local n = #vim.tbl_filter(has_changes, vim.api.nvim_list_bufs())
  local note = n == 0 and "" or n == 1 and "  changes pending" or ("  changes pending in %d folders"):format(n)
  return " %<" .. path:gsub("%%", "%%%%") .. "%#DiagnosticWarn#" .. note -- A long path is cut, not the note
end

local function close_window()
  leaving(function()
    local ok, err = pcall(vim.cmd.close) -- The last window can't close
    if not ok then vim.notify((tostring(err):gsub("^.-Vim:", "")), vim.log.levels.ERROR) end
  end)
end

local M = { leaving = leaving, winbar = winbar, close_window = close_window }

-- q: closes the folder
function M.close() leaving(require("oil.actions").close.callback) end

-- l: opens the file or folder on the line. A line that's new, renamed or pasted from another folder isn't there yet, so
-- it's applied first
function M.open()
  local oil = require("oil")
  local entry, dir, select = oil.get_cursor_entry(), oil.get_current_dir(), require("oil.actions").select.callback
  if not entry or not dir or entry.id == 0 then return select() end
  local changed = entry.id == nil or entry.parsed_name ~= entry.name
    or require("oil.cache").get_parent_url(entry.id) ~= vim.api.nvim_buf_get_name(0)
  if changed then
    return require("core.unsaved").oil("ask", function(ok, key) if ok and key == "y" then vim.schedule(select) end end)
  end
  if entry.type == "directory" then return select() end
  -- By its path, as discarding changes can move the cursor to another line
  local path = dir .. entry.name
  leaving(function() vim.cmd.edit(vim.fn.fnameescape(path)) end)
end

-- Enter: saves, as in files. An error (a line oil can't read) shows as :w's message would, without a stack trace
function M.apply()
  if require("oil.mutator").is_mutating() then return end -- Enter again while the question is up
  local ok, err = pcall(vim.cmd.write)
  if not ok then vim.notify((tostring(err):gsub("^.*Vim%(%a*%):", "")), vim.log.levels.ERROR) end
end

-- -: back to the file the folder was opened from
function M.back()
  local oil = require("oil")
  local from = vim.w.oil_original_buffer
  if from and vim.api.nvim_buf_is_valid(from) then leaving(oil.close) else oil.open() end
end


-- Git status of the files in an oil folder: git's letter after each changed file, and the name in its colour. git is
-- asked when a folder opens and after changes, and the marks are drawn from each line's file name on every redraw, so
-- they follow the lines however they move (a sort, a paste, a ! filter)
local git_ns = vim.api.nvim_create_namespace("oil_git")
local git_hl = { ["?"] = "Added", A = "Added", M = "Changed", R = "Changed", U = "DiagnosticError" }
local git_status = {} -- Folder buffer -> { name in it -> git's letter }

local function show_git(buf)
  local dir = require("oil").get_current_dir(buf)
  if not dir or vim.fn.isdirectory(dir) == 0 then return end
  -- -z gives names as they are (git otherwise quotes and escapes unusual ones), but from the repo's top folder, so
  -- git also says where this folder is in it
  local cmd = { "sh", "-c", "git rev-parse --show-prefix && git -c color.status=false status --short -z ." }
  vim.system(cmd, { cwd = dir, text = true }, function(result)
    if result.code ~= 0 then return end
    local prefix, rest = result.stdout:match("^([^\n]*)\n(.*)$")
    local status, fields = {}, vim.split(rest or "", "\0", { plain = true })
    local i = 1
    while i <= #fields do
      local line = fields[i]
      local xy, path = line:sub(1, 2), line:sub(4)
      if xy:find("[RC]") then i = i + 1 end -- A rename's or copy's old name follows
      if path:sub(1, #prefix) == prefix then path = path:sub(#prefix + 1) end
      local letter = xy:find("U") and "U" or xy == "??" and "?" or vim.trim(xy):sub(1, 1)
      local name, under = path:match("^([^/]*)(/?.*)$")
      -- "" is this folder itself, as when git doesn't track it: everything in it then has its letter
      if name and line ~= "" then status[name] = (under ~= "" and under ~= "/") and (status[name] or "M") or letter end
      i = i + 1
    end
    vim.schedule(function()
      if not vim.api.nvim_buf_is_valid(buf) then return end
      git_status[buf] = status
      vim.api.nvim__redraw({ buf = buf, valid = false })
    end)
  end)
end

vim.api.nvim_set_decoration_provider(git_ns, {
  on_win = function(_, _, buf) return git_status[buf] ~= nil end,
  on_line = function(_, _, buf, row)
    local entry = require("oil").get_entry_on_line(buf, row + 1)
    if not entry then return end
    local letter = git_status[buf][entry.name] or git_status[buf][""]
    if not letter or letter == "D" then return end
    local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ""
    local start = line:find(entry.name, 1, true)
    if not start then return end -- Renamed
    local hl = git_hl[letter] or "Changed"
    vim.api.nvim_buf_set_extmark(buf, git_ns, row, start - 1, { end_col = start - 1 + #entry.name, hl_group = hl,
      virt_text = { { " " .. letter, hl } }, ephemeral = true })
  end,
})
vim.api.nvim_create_autocmd("BufWipeout", { callback = function(args) git_status[args.buf] = nil end })

vim.api.nvim_create_autocmd("User", {
  pattern = "OilEnter",
  callback = function(args) show_git(args.data.buf) end,
})
-- Leaving the folders some other way (a picker, :e, Ctrl+O, closing the window) with unsaved changes lists them, to
-- apply or discard (unsaved.lua), or, if the window is still open, to put the folder back in it. Moving between
-- folders doesn't, as a file cut in one can be pasted in another
vim.api.nvim_create_autocmd("BufWinLeave", {
  callback = function(args)
    if vim.bo[args.buf].filetype ~= "oil" then return end
    local win, folder = vim.api.nvim_get_current_win(), args.buf
    vim.schedule(function()
      local shown = vim.tbl_contains(vim.api.nvim_list_wins(), function(w) return is_oil(vim.api.nvim_win_get_buf(w)) end,
        { predicate = true })
      local unsaved = vim.iter(vim.api.nvim_list_bufs()):any(function(b) return is_oil(b) and vim.bo[b].modified end)
      if unsaved and not shown and not require("oil.mutator").is_mutating() then
        local open = vim.api.nvim_win_is_valid(win)
        require("core.unsaved").oil(open and "left" or "leave", function(ok)
          if not ok and vim.api.nvim_win_is_valid(win) and vim.api.nvim_buf_is_valid(folder) then
            vim.api.nvim_win_set_buf(win, folder)
          end
        end)
      end
    end)
  end,
})

-- git is asked again after changes
local function show_git_all()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "oil" then show_git(buf) end
  end
end
vim.api.nvim_create_autocmd("User", { pattern = "OilMutationComplete", callback = show_git_all })
vim.api.nvim_create_autocmd({ "BufWritePost", "FocusGained" }, { callback = show_git_all })

-- Changes not applied yet show in the gutter as git's do (core/gutter.lua draws them): a bar in git's added colour for a
-- new, copied or pasted line, and in its changed colour for a renamed one. Deleted files are listed crossed out below
-- the folder, and deleted folders with how many files they hold
local change_ns = vim.api.nvim_create_namespace("oil_changes")

-- A folder is deleted with everything in it, so the question and the folder view say how much that is: the files all
-- the way down, counted up to 10,000. Counted again after changes are applied
local counts = {}
local function count_files(path)
  if not counts[path] then
    local n = 0
    for _, type in vim.fs.dir(path, { depth = math.huge }) do
      if type ~= "directory" then n = n + 1 end
      if n == 10000 then break end
    end
    counts[path] = n == 0 and "empty" or n == 1 and "1 file" or n == 10000 and "10,000+ files" or n .. " files"
  end
  return counts[path]
end

local function show_changes(buf)
  if not is_oil(buf) then return end
  vim.api.nvim_buf_clear_namespace(buf, change_ns, 0, -1)
  if not vim.bo[buf].modified then return end
  local url = vim.api.nvim_buf_get_name(buf)
  local cache, oil = require("oil.cache"), require("oil")
  -- kept: ids still on a line with their own name. A second line with the same id and name (yyp) is a copy
  local lines, kept = {}, {}
  for lnum = 1, vim.api.nvim_buf_line_count(buf) do
    local entry = oil.get_entry_on_line(buf, lnum)
    if entry and entry.parsed_name ~= "" then
      local here = entry.id and cache.get_parent_url(entry.id) == url
      lines[lnum] = { entry = entry, here = here }
      if here and entry.parsed_name == entry.name then
        if kept[entry.id] then lines[lnum].copy = true else kept[entry.id] = true end
      end
    end
  end
  local present = {}
  for lnum, line in pairs(lines) do
    local entry, hl = line.entry, nil
    if line.here then present[entry.id] = true end
    if not line.here or line.copy then hl = "GitSignsAdd" -- New, or pasted from another folder
    elseif entry.parsed_name ~= entry.name then hl = kept[entry.id] and "GitSignsAdd" or "GitSignsChange" end
    if hl then vim.api.nvim_buf_set_extmark(buf, change_ns, lnum - 1, 0, { sign_text = "┃", sign_hl_group = hl }) end
  end
  -- From oil's own reading of the folder, so files it hides (.git) aren't counted, and the question lists the same
  local deleted = {}
  local ok, diffs = pcall(require("oil.mutator.parser").parse, buf)
  for _, diff in ipairs(ok and diffs or {}) do
    if diff.type == "delete" and not present[diff.id] then
      local entry = cache.get_entry_by_id(diff.id)
      local line = { { "   " }, { diff.name, { "Removed", "OilDeleted" } } }
      if entry and entry[3] == "directory" then
        line[2][1] = diff.name .. "/"
        table.insert(line, { " (" .. count_files(oil.get_current_dir(buf) .. diff.name) .. ")", "Comment" })
      end
      table.insert(deleted, line)
    end
  end
  table.sort(deleted, function(a, b) return a[2][1] < b[2][1] end)
  if #deleted > 0 then
    vim.api.nvim_buf_set_extmark(buf, change_ns, vim.api.nvim_buf_line_count(buf) - 1, 0, { virt_lines = deleted })
  end
end
local function deleted_hl() vim.api.nvim_set_hl(0, "OilDeleted", { strikethrough = true }) end
deleted_hl()
vim.api.nvim_create_autocmd("ColorScheme", { callback = deleted_hl })
vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
  callback = function(ev)
    if vim.bo[ev.buf].filetype ~= "oil" then return end
    -- An edit that ends as it started (a line moved down and back up) leaves nvim's modified flag on, and oil would
    -- then refuse to sort, ask before leaving, and so on, with nothing to apply
    if ev.event == "TextChanged" and vim.bo[ev.buf].modified and not has_changes(ev.buf) then
      vim.bo[ev.buf].modified = false
    end
    show_changes(ev.buf)
  end,
})
vim.api.nvim_create_autocmd("User", {
  pattern = { "OilEnter", "OilMutationComplete" },
  callback = function()
    counts = {}
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do show_changes(buf) end
  end,
})

M.count_files = count_files
return M
