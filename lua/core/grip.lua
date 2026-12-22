-- grip serves a Markdown file as GitHub would show it, at a localhost address to open in the browser. It renders it
-- through GitHub's API and reloads the page on each save
local M = {}
local server, server_file

-- Previews this Markdown file, or from any other file the project's README (opened here too). The address is shown as
-- a message, and open(url), if given, opens it
function M.preview(open)
  local file = vim.bo.filetype == "markdown" and vim.api.nvim_buf_get_name(0) or nil
  if not file then
    local root = vim.fs.root(0, { ".git", "package.json", "pyproject.toml", "CMakeLists.txt" }) or vim.fn.getcwd()
    for _, name in ipairs({ "README.md", "readme.md", "Readme.md" }) do
      if vim.uv.fs_stat(vim.fs.joinpath(root, name)) then file = vim.fs.joinpath(root, name) break end
    end
    if not file then return vim.notify("No README.md in " .. root) end
    pcall(vim.cmd.edit, vim.fn.fnameescape(file)) -- A swap file left by a killed nvim is an error here
  end
  if vim.fn.executable("grip") == 0 then
    return vim.notify("grip isn't installed (pip install grip)", vim.log.levels.WARN)
  end
  -- grip uploads the file to GitHub to render it, so the first preview asks before doing that
  local state = require("core.state")
  local saved = state.read(state.toggles)
  if not saved.grip_allowed then
    local key = require("core.question")({ title = "Allow from now on?",
      lines = { "grip previews Markdown by uploading it to GitHub" }, keys = "y: allow   n: don't" })
    if key ~= "y" then return end
    saved.grip_allowed = true
    state.write(state.toggles, saved)
  end
  local port = tostring(6419 + vim.fn.getpid() % 500)
  local url = "http://localhost:" .. port
  vim.notify("grip: " .. url)
  if server and server_file == file then -- Still running for this file
    if open then open(url) end
    return
  end
  if server then server:kill("sigterm") end
  local this
  this = vim.system({ "grip", file, port }, {}, function()
    if server == this then server = nil end
  end)
  server, server_file = this, file
  if open then vim.defer_fn(function() open(url) end, 1500) end -- Once grip answers
end

vim.api.nvim_create_autocmd("VimLeavePre", {
  callback = function()
    if server then server:kill("sigterm") end
  end,
})

return M
