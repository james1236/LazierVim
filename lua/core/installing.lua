-- On the first start, and after a parser or language server is added to the lists, treesitter's parsers
-- (plugins.lua) and Mason's language servers (lsp.lua) install in the background. One line counts them, as
-- "Installing 3/24 parsers, 5/12 language servers", and ends with "Installed …". Their own messages for each one
-- are hidden meanwhile (messages.lua). Errors still show, and :messages has the rest
local M = {}

local jobs, order = {}, {} -- What's installing: name -> { total, done, finished }
local id -- The progress message, replaced each time

local function show()
  local parts, done, total, running, failed = {}, 0, 0, false, false
  for _, name in ipairs(order) do
    local job = jobs[name]
    done, total, running = done + job.done, total + job.total, running or not job.finished
    local part = ("%d/%d %s"):format(job.done, job.total, name)
    -- A finished job with fewer done than it started had some fail
    if job.finished and job.done < job.total then
      failed, part = true, part .. (" (%d failed)"):format(job.total - job.done)
    end
    table.insert(parts, part)
  end
  if total == 0 then return end
  local text = (running and "Installing " or "Installed ") .. table.concat(parts, ", ")
  if failed and not running then text = text .. ", :messages has the errors" end
  id = vim.api.nvim_echo({ { text } }, not running, {
    id = id, kind = "progress", source = "setup", title = "Setup",
    status = running and "running" or failed and "failed" or "success", percent = math.floor(100 * done / total),
  })
  if not running then jobs, order, id = {}, {}, nil end
end

local function job(name)
  if not jobs[name] then
    jobs[name] = { total = 0, done = 0, failed = 0 }
    table.insert(order, name)
  end
  return jobs[name]
end

-- total more to install under name; finished once that many are done
function M.add(name, total)
  local j = job(name)
  j.total, j.finished = j.total + total, false
  show()
end

-- One more done, or failed
function M.done(name, failed)
  local j = job(name)
  if failed then j.failed = j.failed + 1 else j.done = math.min(j.done + 1, j.total) end
  j.finished = j.done + j.failed >= j.total
  vim.schedule(show)
end

-- Messages messages.lua leaves out while something installs: one per parser and server, but not errors
function M.hides(text)
  if not next(jobs) then return false end
  return text:find("^%[nvim%-treesitter/[^%]]*%]: ") ~= nil
    or text:find("^%[mason%-lspconfig%.nvim%] installing ") ~= nil
    or text:find("^%[mason%-lspconfig%.nvim%] .* was successfully installed$") ~= nil
end

-- Parsers: counted as they appear on disk, and finished when treesitter says so (an error included)
function M.parsers(languages)
  local ts = require("nvim-treesitter")
  local installed = function() return #vim.tbl_filter(function(l) return vim.list_contains(ts.get_installed(), l) end, languages) end
  local missing = #languages - installed()
  local task = ts.install(languages)
  if missing == 0 then return end
  M.add("parsers", missing)
  local start, timer = #languages - missing, assert(vim.uv.new_timer())
  timer:start(300, 300, vim.schedule_wrap(function()
    jobs.parsers.done = math.min(installed() - start, missing)
    show()
  end))
  task:await(vim.schedule_wrap(function()
    timer:stop()
    timer:close()
    jobs.parsers.done, jobs.parsers.finished = installed() - start, true -- Fewer than all, if one failed
    show()
    -- nvim only looks for new parsers once 'runtimepath' changes, so setting it again finds them. Then files opened
    -- while they installed get highlighting too (plugins.lua)
    vim.o.runtimepath = vim.o.runtimepath
    vim.cmd.doautoall({ "start_treesitter FileType", mods = { silent = true } })
  end))
end

-- Language servers: each install Mason starts adds one, and each that ends counts as done or failed
function M.servers()
  local registry = require("mason-registry")
  registry:on("package:install:handle", vim.schedule_wrap(function() M.add("language servers", 1) end))
  registry:on("package:install:success", function() M.done("language servers") end)
  registry:on("package:install:failed", function() M.done("language servers", true) end)
  -- Files opened before their server installed start it now
  registry:on("package:install:success", vim.schedule_wrap(function()
    vim.cmd.doautoall({ "nvim.lsp.enable FileType", mods = { silent = true } })
  end))
end

return M
