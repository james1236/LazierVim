-- Settings for particular folders, kept in lua/local/folder-settings.json (git-ignored), one line per folder:
--
--   "~/dotfiles": {"theme": "bearded-arc", "run": "./install.sh"},
--   "~/notes": {"copilot": false},
--
-- A folder's settings also apply in its subfolders, and a subfolder's own setting wins. The settings are:
--   theme        the theme nvim starts with there, in place of the one picked with <leader>uC
--   run          the command <leader>r runs (in that folder), set with <leader>R
--   copilot      false turns Copilot off there, for files there too
--   clangd       the command that starts clangd, as a list
local state = require("core.state")
local M = {}

M.file = vim.fn.stdpath("config") .. "/lua/local/folder-settings.json"

-- The folder (as written in the file) closest to dir that sets key, and its value
function M.get(dir, key)
  dir = vim.fn.resolve(vim.fn.fnamemodify(dir, ":p")):gsub("/$", "")
  local best, best_folder, best_len = nil, nil, -1
  for folder, settings in pairs(state.read(M.file)) do
    local path = vim.fn.resolve(vim.fn.expand(folder)):gsub("/$", "")
    if settings[key] ~= nil and #path > best_len and (dir == path or vim.startswith(dir, path .. "/")) then
      best, best_folder, best_len = settings[key], folder, #path
    end
  end
  return best, best_folder and vim.fn.expand(best_folder)
end

-- Sets key for dir itself (nil removes it), keeping the file's one line per folder, in order
function M.set(dir, key, value)
  local all = state.read(M.file)
  local folder = vim.fn.fnamemodify(dir, ":~"):gsub("/$", "")
  all[folder] = all[folder] or {}
  all[folder][key] = value
  if vim.tbl_isempty(all[folder]) then all[folder] = nil end -- A folder with no settings left
  local folders = vim.tbl_keys(all)
  table.sort(folders)
  local lines = {}
  for i, f in ipairs(folders) do
    lines[i] = "  " .. vim.json.encode(f) .. ": " .. vim.json.encode(all[f]) .. (i < #folders and "," or "")
  end
  vim.fn.mkdir(vim.fs.dirname(M.file), "p")
  vim.fn.writefile(vim.list_extend({ "{" }, vim.list_extend(lines, { "}" })), M.file)
end

return M
