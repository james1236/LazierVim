-- Settings this config keeps between starts in JSON files: toggles.json (toggles.lua and grip.lua, in nvim's state
-- folder), cheatsheet-marks.json (cheatsheet.lua, also there) and folder-settings.json (folders.lua, in lua/local)
local M = {}

M.toggles = vim.fn.stdpath("state") .. "/toggles.json"

function M.read(path)
  local ok, value = pcall(function() return vim.json.decode(table.concat(vim.fn.readfile(path), "\n")) end)
  return ok and type(value) == "table" and value or {}
end

-- One setting a line, sorted, so the file reads well and changes show as single lines in a diff
function M.write(path, value)
  local keys = vim.tbl_keys(value)
  table.sort(keys)
  local lines = vim.tbl_map(function(k) return "  " .. vim.json.encode(k) .. ": " .. vim.json.encode(value[k]) end, keys)
  for i = 1, #lines - 1 do lines[i] = lines[i] .. "," end
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile(vim.list_extend({ "{" }, vim.list_extend(lines, { "}" })), path)
end

return M
