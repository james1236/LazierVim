-- Before quitting or closing, ask() lists what would be lost in one window (question.lua) and asks about each in turn,
-- top first: programs still running in terminals (y stops it), then changes in oil folders (all applied or discarded
-- together), then unsaved files (y saves it, n doesn't). a and d answer the rest the same way, and c (or Ctrl+C)
-- cancels, returning false (files saved by then stay saved). Before running something, ask({ before_run = true }) asks
-- only about files and has no cancel. ask({ buf = buf }) asks about that buffer only, ask({ except = buf }) about all
-- but that one, and opts.doing titles the window ("Before quitting" if not given). With folder changes the window comes
-- after ask() has returned, so ask() returns false then and runs opts.retry (the quit, say) once all are answered
local M = {}

-- Returns false if the file couldn't be written, a file without a name say
local function save(buf)
  local ok, err = pcall(vim.api.nvim_buf_call, buf, function() vim.cmd("write") end)
  -- After the key that clears the question, which would clear this too
  if not ok then vim.defer_fn(function() vim.notify((tostring(err):gsub("^.-Vim%(?%a*%)?:", "")), vim.log.levels.WARN) end, 50) end
  return ok
end

-- In place of oil's popup, every change to the folders is listed in a question (question.lua) and applied only on y. Nothing else applies them: oil itself would skip
-- the question for a rename or a few new files, and so would :w with confirm = false. What else the keys do depends on why it asks (context, set by M.oil):
--   nil (Enter or :w in a folder): N goes back to the edits, D discards them
--   "leave" (no folder shown any more, its window closed): D or N discards them, as there's nothing to go back to
--   "left" (the window now shows something else): D or N discards them, C puts the folder back
--   "ask" (quitting, closing): N discards them and goes on to the files, D discards those too, C stops
local context, answer
local with_files -- Running programs and unsaved files listed with the folders' changes (ask()): { files, programs }
-- Puts each folder back as it was shown, as an edit of its own, so u brings the changes back. oil clears a folder's
-- undo history each time it draws it, so the state undo 0 goes back to is the folder as drawn. oil's own discard draws
-- the folders again, clearing their history and the changes with it, and is only the fallback
local function discard_oil(only)
  for _, buf in ipairs(only and { only } or vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "oil" and vim.bo[buf].modified then
      local ok = pcall(vim.api.nvim_buf_call, buf, function()
        local now, modifiable = vim.fn.undotree().seq_cur, vim.bo.modifiable
        vim.bo.modifiable = true
        vim.cmd("silent undo 0")
        local drawn = vim.api.nvim_buf_get_lines(0, 0, -1, false)
        vim.cmd("silent undo " .. now)
        vim.api.nvim_buf_set_lines(0, 0, -1, false, drawn)
        vim.bo.modifiable, vim.bo.modified = modifiable, false
      end)
      if not ok and not only then require("oil").discard_all_changes() end
    end
  end
  -- oil's discard draws the folders again after this returns, and a quit shouldn't find them unsaved before that
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "oil" then vim.bo[buf].modified = false end
  end
end
local colours = { CREATE = "Added", DELETE = "Removed", TRASH = "Removed", MOVE = "Changed", COPY = "Changed",
  CHANGE = "Changed", SAVE = "Changed", STOP = "Removed" }
local function colour(lines)
  return function(buf, ns)
    for i, line in ipairs(lines) do
      local word = line:match("%u+")
      if colours[word] then vim.hl.range(buf, ns, colours[word], { i - 1, 1 }, { i - 1, 1 + #word }) end
    end
  end
end
local stopped -- The combined question (ask()) was cancelled partway

-- What's running in a terminal buffer, as one "STOP command" line each, or nil. A shell at its prompt isn't running
-- anything: what it started (in the background too) is, and would be stopped with it. What's detached from it (nohup,
-- setsid, a daemon) carries on after nvim anyway
local function command_line(pid)
  local f = io.open("/proc/" .. pid .. "/cmdline", "rb")
  local line = f and f:read("*a"):gsub("%z+$", ""):gsub("%z", " ")
  if f then f:close() end
  if line and line ~= "" then return line end
  local proc = vim.api.nvim_get_proc(pid)
  return proc and proc.name or ("process " .. pid)
end
-- fzf-lua keeps the last search's fzf running in a hidden buffer, to resume it as it was. Stopping it loses nothing
local function running(buf)
  if vim.bo[buf].buftype ~= "terminal" or vim.bo[buf].filetype == "fzf" then return nil end
  local ok, pid = pcall(vim.fn.jobpid, vim.bo[buf].channel)
  if not ok or pid <= 0 then return nil end -- Exited
  local proc = vim.api.nvim_get_proc(pid)
  if not proc then return nil end
  local pids = { pid }
  if proc.name == vim.fs.basename(vim.o.shell) then pids = vim.api.nvim_get_proc_children(pid) end
  if #pids == 0 then return nil end
  return vim.tbl_map(function(p) return "STOP " .. command_line(p) end, pids), pids, pids[1] == pid
end

-- Stops what running() found straight away, so it stays stopped when a later question is cancelled. A shell's
-- programs are stopped and the shell is left at its prompt
local function stop(program)
  if program.job then return vim.fn.jobstop(vim.bo[program.buf].channel) end
  for _, pid in ipairs(program.pids) do vim.uv.kill(pid, "sigterm") end
end

-- Running programs, then a folder's changes, then unsaved files, each its own step (question.steps). For a program,
-- y lets it be stopped and c cancels. For a file, y saves it and n leaves it unsaved, with a and d for
-- all the rest. folder_key gets the key for the folders' changes. Returns false if cancelled
local function steps(files, actions, before_run, programs, doing)
  local items = {}
  for _, program in ipairs(programs or {}) do table.insert(items, { lines = program.lines, program = program }) end
  if actions then table.insert(items, { lines = actions, folder = true }) end
  for _, file in ipairs(files) do table.insert(items, { lines = { "SAVE " .. file.name }, file = file }) end
  local folder_key
  local all = before_run and "a: yes to all" or "a: yes to all   d: no to all"
  local ok = require("core.question").steps(items, {
    -- The title is about the whole list, which can mix kinds, and the keys say what the top one's answers do
    title = function(_, i, n) return (doing or "Before quitting") .. (n > 1 and (" (%d/%d)"):format(i, n) or "") end,
    keys = function(left, item)
      if item.program then return "y: stop it" .. (left > 1 and "   a: yes to all" or "") .. "   c: cancel" end
      local yes_no = item.folder and "y: apply   n: discard" or "y: save   n: don't save"
      return yes_no .. (left > 1 and "   " .. all or "") .. (before_run and "" or "   c: cancel")
    end,
    colour = function(buf, ns, lines) colour(lines)(buf, ns) end,
    answer = function(item, key)
      if item.program then
        if key == "y" then stop(item.program) end
        return key == "y"
      end
      if item.folder then folder_key = key elseif key == "y" then return save(item.file.buf) end
    end,
  })
  return ok, folder_key
end

-- Asked straight away, not scheduled as oil's is, or a key typed right after Enter (y, say) would start a command first
require("oil.mutator.confirmation").show = function(actions, _, proceed)
  local why, listed = context, with_files
  context, with_files = nil, nil
  if #actions == 0 then return proceed(true) end
  local util, columns = require("oil.util"), require("oil.columns")
  local lines = {}
  for _, action in ipairs(actions) do
    local adapter = util.get_adapter_for_action(action)
    local line = action.type == "change" and columns.render_change_action(adapter, action) or adapter.render_action(action)
    line = vim.trim((line:gsub("\n", "")))
    if action.type == "delete" and action.entry_type == "directory" then
      line = ("%s (%s)"):format(line, require("core.explorer").count_files(select(2, util.parse_url(action.url))))
    end
    table.insert(lines, line)
  end
  if listed and (#listed.files > 0 or #listed.programs > 0) then
    local ok
    ok, answer = steps(listed.files, lines, false, listed.programs, listed.doing)
    stopped = not ok
  else
    local keys = ({ leave = "y: apply   d/n: discard", left = "y: apply   d/n: discard   c: go back",
      ask = "y: apply   d/n: discard   c: cancel" })[why] or "y: apply   n: back   d: discard"
    answer = require("core.question")({ title = "Apply these changes?", lines = lines, keys = keys, colour = colour(lines) })
  end
  proceed(answer == "y")
  if answer == "d" and not why then vim.schedule(discard_oil) end
end

-- Asks about the changes in every oil folder (context above), then done(true) runs once they're applied or discarded,
-- or done(false) on Cancel, or when oil can't read a line, which it marks. Then done gets the key pressed, nil when
-- there was nothing to apply, and whether the question was cancelled after the folders' changes were answered
function M.oil(why, done)
  context, answer, stopped = why, nil, false
  require("oil").save({ confirm = true }, function(err)
    context, with_files = nil, nil
    local cancelled = err == "Canceled" and (why == "ask" or why == "left") and answer ~= "n" and answer ~= "d"
    if err == "Canceled" and not cancelled then discard_oil() end
    done(not err or (err == "Canceled" and not cancelled), answer, stopped)
  end)
end

local answered -- The files and programs were answered with the folders' changes

function M.ask(opts)
  opts = opts or {}
  if answered then
    answered = false
    return true
  end
  local bufs = opts.buf and { opts.buf } or vim.api.nvim_list_bufs()
  bufs = vim.tbl_filter(function(b) return b ~= opts.except end, bufs)
  local files = {}
  for _, buf in ipairs(bufs) do
    if vim.bo[buf].modified and vim.bo[buf].buflisted and vim.bo[buf].buftype == "" then
      local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":~:.")
      table.insert(files, { name = name == "" and "[No Name]" or name, buf = buf })
    end
  end
  -- Folders with changes come first in the same question, which oil asks once it has worked out their changes, after
  -- ask() has returned. A run doesn't need them applied
  local programs = {}
  if not opts.before_run then
    for _, buf in ipairs(bufs) do
      local lines, pids, job = running(buf)
      if lines then table.insert(programs, { lines = lines, pids = pids, job = job, buf = buf }) end
    end
  end
  local folders = vim.iter(bufs):any(function(b) return vim.bo[b].modified and vim.bo[b].filetype == "oil" end)
  if folders and not opts.before_run then
    with_files = { files = files, programs = programs, doing = opts.doing }
    M.oil("ask", function(ok, key, cancelled)
      if not ok or cancelled then return end
      answered = key ~= nil and opts.retry ~= nil -- nil: nothing to apply after all, so the files are asked about
      if opts.retry then vim.schedule(opts.retry) end
    end)
    return false
  end
  if #files == 0 and #programs == 0 then return true end
  local ok = steps(files, nil, opts.before_run, programs, opts.doing)
  return ok or opts.before_run
end

-- :q and :qa ask the same way as <leader>q in place of nvim's own question. :q! (and ZQ) drops this buffer's changes
-- without asking, but in the last window still asks about the rest, as nvim's own :q! does
function M.quit(all, drop)
  local win = vim.api.nvim_get_current_win()
  local windows = vim.tbl_filter(function(w) return vim.api.nvim_win_get_config(w).relative == "" end, vim.api.nvim_list_wins())
  if not all and (#windows > 1 or windows[1] ~= win or vim.fn.getcmdwintype() ~= "") then
    if drop then return vim.cmd("quit!") end
    -- A folder with changes not applied asks first, and can stay (explorer.lua)
    if vim.bo.filetype == "oil" then return require("core.explorer").leaving(function() vim.cmd("quit") end) end
    return vim.cmd("quit")
  end
  local buf = vim.api.nvim_get_current_buf()
  if drop then discard_oil(buf) end
  local except = drop and buf or nil
  if M.ask({ except = except, retry = function() M.quit(all, drop) end }) then vim.cmd("qa!") end
end
-- :restart and ZR stop nvim with :qall, which would ask in nvim's own way. They ask here instead, then restart with
-- what's left unsaved discarded. ZR with a count is nvim's own (without the session, or without checking at 9)
function M.restart()
  if M.ask({ retry = M.restart, doing = "Before restarting" }) then vim.cmd("restart +qall!") end
end
vim.api.nvim_create_user_command("Restart", M.restart, { desc = "Restart nvim, asking about unsaved files" })
vim.keymap.set("n", "ZR", function() return vim.v.count == 0 and "<Cmd>Restart<CR>" or "ZR" end,
  { expr = true, desc = "Restart, asking about unsaved files" })
vim.api.nvim_create_user_command("Quit", function(o) M.quit(false, o.bang) end,
  { bang = true, desc = "Close the window, asking about unsaved files" })
vim.keymap.set("n", "ZQ", function() M.quit(false, true) end, { desc = "Close the window, dropping this file's changes" })
vim.keymap.set("n", "<C-w>q", function() M.quit(false) end, { desc = "Close the window, asking about unsaved files" })
vim.api.nvim_create_user_command("QuitAll", function() M.quit(true) end, { desc = "Quit, asking about unsaved files" })
-- nvim's own :wqa would show the question about folders blank, as it's already quitting when it asks. :wqa! doesn't
-- ask, so it discards the folders' changes, as :qa! does
vim.api.nvim_create_user_command("WriteQuitAll", function(o)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[buf].modified and vim.bo[buf].buflisted and vim.bo[buf].buftype == "" then save(buf) end
  end
  if not o.bang then return M.quit(true) end
  discard_oil()
  vim.cmd("qa!")
end, { bang = true, desc = "Save every file and quit, asking about changes to folders" })
-- :wq and :x save this file first, then quit the same way, and :wqa and :xa (and with !) save every file. In a folder, :Quit asks
-- about its changes anyway, and quits once they're applied
local function write_quit() return vim.bo.filetype == "oil" and "Quit" or "update | Quit" end
local commands = { restart = "Restart", q = "Quit", quit = "Quit", qa = "QuitAll", qall = "QuitAll", quitall = "QuitAll", wq = write_quit,
  x = write_quit, xit = write_quit, exit = write_quit, wqa = "WriteQuitAll", wqall = "WriteQuitAll", xa = "WriteQuitAll",
  xall = "WriteQuitAll" }
-- Also after :confirm, which would otherwise ask in nvim's own way
for typed, command in pairs(commands) do
  vim.keymap.set("ca", typed, function()
    local line = vim.fn.getcmdline():gsub("^conf%a*%s+", "")
    local alone = vim.fn.getcmdtype() == ":" and line == typed
      and (vim.v.char == "\r" or vim.v.char == "!" and (command == "WriteQuitAll" or command == "Quit"))
    return alone and (type(command) == "function" and command() or command) or typed
  end, { expr = true })
end

vim.keymap.set("n", "ZZ", function() vim.cmd(write_quit()) end, { desc = "Save and close the window, asking about other unsaved files" })

return M
