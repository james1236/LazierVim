-- Keys and settings kept out of git. Copy this folder to lua/local, which git ignores. init.lua loads it last, so a
-- key set here replaces the config's own
local map = vim.keymap.set
local cheatsheet = require("core.cheatsheet")

-- A key of your own. Space keys with a description show under Other in the cheat sheet (Space Space), and
-- cheatsheet.add puts a key in one of its sections
-- map("n", "<leader>T", "<cmd>split | terminal<cr>", { desc = "Terminal below" })
-- cheatsheet.add("Windows", "<leader>T")

-- Remove one of the config's keys
-- vim.keymap.del("n", "<leader>F")

-- Open grip's page (Space G) with your own command
-- map("n", "<leader>G", function()
--   require("core.grip").preview(function(url) vim.system({ "firefox", url }) end)
-- end, { desc = "Markdown preview (grip)" })
