-- Settings for base46 (nvchad's themes), which reads them from a module with this name
return {
  base46 = {
    -- The theme for every folder without one in folder-settings.json: the one last chosen in the picker (<leader>uC,
    -- kept in toggles.json), or this. Good themes: gruvchad, gruvbox, bearded-arc, ayu_light, ashes, decay
    theme = require("core.state").read(require("core.state").toggles).theme or "doomchad",
    theme_toggle = { "doomchad", "penumbra_light" }, -- The second is <leader>ub's light theme until one is picked
    -- Comments are far too dark in every theme. base46 draws changed lines in a diff grey, and the changed text in
    -- them white: yellow, like changes elsewhere
    hl_override = {
      ["@comment"] = { link = "Comment" },
      DiffChange = { fg = "yellow", bg = { "yellow", "black", 90 } },
      DiffText = { fg = "yellow", bg = { "yellow", "black", 70 } },
    },
    -- ANSI red is actually red (orange in some themes)
    hl_add = {
      AnsiRed = { fg = "#ff0000" },
    },
    integrations = {},
    changed_themes = {},
    -- Colours for plugins that aren't used here
    excluded = { "blankline", "blink", "cmp", "nvcheatsheet", "nvimtree", "tbline", "telescope", "whichkey" },
  },
  ui = {
    statusline = { enabled = true, theme = "minimal" }, -- Which St_ colours statusline.lua gets
    -- Not used here, but the eldritch theme reads them
    telescope = { style = "borderless" },
    cmp = { style = "default" },
  },
}
