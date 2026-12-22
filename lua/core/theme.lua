-- Themes come from nvchad's base46, which compiles each theme's highlights into files in base46_cache. They're
-- compiled again only when the theme, nvconfig.lua or base46 has changed since nvim last compiled them here, or when
-- anything has compiled them since (the theme picker, the light theme, another nvim)
vim.g.base46_cache = vim.fn.stdpath("data") .. "/base46_cache/"

-- The one function base46 uses from plenary.nvim, so it needn't be installed
package.preload["plenary.reload"] = function()
  return { reload_module = function(name)
    for loaded in pairs(package.loaded) do
      if vim.startswith(loaded, name) then package.loaded[loaded] = nil end
    end
  end }
end

local config = require("nvconfig").base46
config.theme = require("core.folders").get(vim.fn.getcwd(), "theme") or config.theme

local function mtime(path)
  local stat = vim.uv.fs_stat(path)
  return stat and stat.mtime.sec + stat.mtime.nsec / 1e9 or 0
end
local base46 = vim.api.nvim_get_runtime_file("lua/base46/init.lua", false)[1] or ""
local config_dir = vim.fn.stdpath("config") .. "/lua/"
local stamp = table.concat({ config.theme, mtime(config_dir .. "nvconfig.lua"), mtime(base46),
  mtime(vim.fs.dirname(base46) .. "/themes/" .. config.theme .. ".lua") }, " ")
local stamp_file = vim.fn.stdpath("state") .. "/base46-stamp"
local compiled = vim.fn.filereadable(stamp_file) == 1 and vim.fn.readfile(stamp_file)[1]

local cache_time = mtime(vim.g.base46_cache .. "defaults")
if compiled == stamp and cache_time > 0 and cache_time <= mtime(stamp_file) then
  for _, file in ipairs(vim.fn.readdir(vim.g.base46_cache)) do
    dofile(vim.g.base46_cache .. file)
  end
else
  require("base46").load_all_highlights()
  vim.fn.mkdir(vim.fs.dirname(stamp_file), "p") -- On the first start, nothing has made nvim's state folder yet
  vim.fn.writefile({ stamp }, stamp_file)
end
