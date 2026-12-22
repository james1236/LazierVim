-- The statusline's modules, in the order they're shown. Each is drawn by a function in
-- require("core.statusline").modules, where one of your own can go too. "%=" splits the left side from the right
local statusline = require("core.statusline")
statusline.order = {
  "mode_clear",
  "filefilepath",
  "modified",
  "diagnostics", -- Hidden with diagnostics
  "git",
  "recording",
  -- No "%=" here: tmux's window list pads itself to centre on the full screen width
  "lsp_msg",
  "tmux",
  "%=",
  "zoom", -- While <leader>z or <leader>k has the window to itself
  "diagnostics_off", -- While <leader>ud hides diagnostics
  "numbers_off", -- While <leader>un hides line numbers
  "transparent", -- While <leader>ut has made the background clear
  "light", -- While <leader>ub has switched to the light theme
  "notepad", -- While <leader>n has notepad mode on
  "copilot",
  "lsp",
  "cursor",
  "progress",
  "tmux_session", -- The session name, just left of the clock
  "clock",
}
return statusline
