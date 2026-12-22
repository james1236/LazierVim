-- The <leader>u toggles (keymaps.lua). Line numbers, transparency, the light theme and the picked theme are kept in
-- toggles.json (in nvim's state folder) and put back on the next start. Their statusline icons are in statusline.lua
local state = require("core.state")
local state_file = state.toggles
local toggled = state.read(state_file)
local function remember(name, on)
  toggled = state.read(state_file) -- Others write to it too (grip.lua)
  toggled[name] = on
  state.write(state_file, toggled)
end

local M = {}
-- Each toggle redraws the statusline, which shows its icon
local function toggle(fn)
  return function()
    fn()
    vim.cmd.redrawstatus({ bang = true })
  end
end

-- Lists the themes with some of their colours, and shows each as you move to it. Enter asks whether the theme is just
-- until nvim quits, the default for folders without one (toggles.json, which nvconfig.lua reads) or for this folder
-- (folder-settings.json), or, where a folder sets a theme, to clear that folder's. A light theme is offered as the
-- light theme <leader>ub switches to in place of the default. Closing either list goes back to the theme shown before
local swatches = { "base01", "base02", "base03", "base04", "base08", "base09", "base0A", "base0B", "base0C", "base0D" }
-- The theme's colours as coloured squares, for fzf
local function swatch_text(name)
  local colors, text = require("base46.themes." .. name).base_16, ""
  for _, key in ipairs(swatches) do
    local r, g, b = colors[key]:match("#(%x%x)(%x%x)(%x%x)")
    text = text .. ("\27[38;2;%d;%d;%dm\u{F14FB} "):format(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16))
  end
  return text .. "\27[0m"
end
-- The light theme (<leader>ub): the one picked for it in the theme list, or nvconfig.lua's second theme_toggle entry
local function light_theme()
  return state.read(state_file).light_theme or require("nvconfig").base46.theme_toggle[2]
end

-- Grey notes in the lists, in the Comment colour (brightened by transparency), as fzf's own grey is too dark
local function grey(text)
  local fg = vim.api.nvim_get_hl(0, { name = "Comment", link = false }).fg
  if not fg then return "\27[90m" .. text .. "\27[0m" end
  return ("\27[38;2;%d;%d;%dm%s\27[0m"):format(math.floor(fg / 65536), math.floor(fg / 256) % 256, fg % 256, text)
end

-- A theme's name, colours, and in grey which it is of the current one, the default, this folder's and the light one
local function theme_line(name, tags)
  local tag = tags[name] and ("  " .. grey(table.concat(tags[name], ", "))) or ""
  return ("%-24s"):format(name) .. swatch_text(name) .. tag
end
M.colorschemes = toggle(function()
  local config = require("nvconfig").base46
  local before, chosen = config.theme, false
  local function show(name)
    if config.theme == name then return end
    config.theme = name
    require("base46").load_all_highlights()
  end
  -- The dark themes, then the light ones, with the cursor starting on the current one
  local names, light = {}, {}
  for _, path in ipairs(vim.api.nvim_get_runtime_file("lua/base46/themes/*.lua", true)) do
    local name = vim.fn.fnamemodify(path, ":t:r")
    table.insert(require("base46.themes." .. name).type == "light" and light or names, name)
  end
  vim.list_extend(names, light)
  local start = 1
  for i, name in ipairs(names) do if name == before then start = i end end
  local tags = {}
  local function tag(theme, word)
    if theme then tags[theme] = tags[theme] or {}; table.insert(tags[theme], word) end
  end
  tag(before, "current")
  tag(state.read(state_file).theme or config.theme_toggle[1], "default")
  tag((require("core.folders").get(vim.fn.getcwd(), "theme")), "folder")
  tag(light_theme(), "light")
  local tag_width = 0
  for _, words in pairs(tags) do tag_width = math.max(tag_width, #table.concat(words, ", ") + 2) end
  require("search").fzf().fzf_exec(vim.tbl_map(function(n) return theme_line(n, tags) end, names), {
    prompt = "Theme> ",
    winopts = {
      height = 0.6, width = 54 + tag_width,
      on_close = vim.schedule_wrap(function() if not chosen then show(before) end end),
    },
    -- The preview shows the theme in nvim, so it has no window of its own
    preview = function(line) show(line[1]:match("%S+")) end,
    fzf_opts = { ["--no-multi"] = true, ["--nth"] = "1", ["--preview-window"] = "nohidden:right:0",
      ["--header"] = vim.g.transparent and grey("Transparency is on") or nil },
    keymap = { fzf = { load = "pos(" .. start .. ")" } },
    actions = {
      enter = function(line)
        if not line[1] then return end
        chosen = true
        local name = line[1]:match("%S+")
        show(name)
        local folders, cwd = require("core.folders"), vim.fn.getcwd()
        local folder_theme, set_by = folders.get(cwd, "theme")
        local default = state.read(state_file).theme or config.theme_toggle[1]
        -- Each choice with the theme it has now, if any, and its colours
        local choices = { { "Just this session", before, id = "session" } }
        -- A light theme can't be the default, but can be the one <leader>ub switches to
        if require("base46.themes." .. name).type == "light" then
          table.insert(choices, { "Default light theme", light_theme(), id = "light" })
        else
          table.insert(choices, { "Default", default, id = "default" })
        end
        table.insert(choices, { "This folder (" .. vim.fn.fnamemodify(cwd, ":~") .. ")",
          set_by == cwd and folder_theme or nil, id = "folder" })
        if set_by then
          local whose = set_by == cwd and "this folder" or vim.fn.fnamemodify(set_by, ":~")
          table.insert(choices, { "Clear " .. whose .. "'s theme", id = "clear" })
        end
        local width, name_width = 0, #name
        for _, c in ipairs(choices) do
          width = math.max(width, vim.fn.strdisplaywidth(c[1]))
          name_width = math.max(name_width, c[2] and #c[2] or 0)
        end
        local lines = vim.tbl_map(function(c)
          local label = c[1] .. string.rep(" ", width - vim.fn.strdisplaywidth(c[1]))
          if not c[2] then return label end
          -- "currently" in grey after the colours, as the first list marks themes
          return ("%s    %-" .. name_width .. "s  %s  %s"):format(label, c[2], swatch_text(c[2]), grey("currently"))
        end, choices)
        local picked = false
        vim.schedule(function()
          require("search").fzf().fzf_exec(lines, {
            prompt = "Use " .. name .. " for> ",
            winopts = {
              -- The swatches are 20 wide, and fzf adds 8 for its margins and scrollbar
              height = #lines + 5, width = width + 4 + name_width + 2 + 20 + #"  currently" + 8,
              on_close = vim.schedule_wrap(function() if not picked then show(before) end end),
            },
            -- The new theme's colours above the current ones, lined up with them
            fzf_opts = {
              ["--no-multi"] = true, ["--no-sort"] = true,
              ["--header"] = string.rep(" ", width + 4)
                .. ("%-" .. name_width .. "s  %s"):format(name, swatch_text(name)),
            },
            actions = {
              enter = function(line)
                local id
                for n, l in ipairs(lines) do
                  if l:gsub("\27%[[%d;]*m", "") == (line[1] or "") then id = choices[n].id end
                end
                if not id then return end
                picked = true
                if id == "default" then
                  remember("theme", name)
                  -- This folder's own theme still wins here
                  if set_by then show(folder_theme) end
                elseif id == "light" then
                  remember("light_theme", name)
                  -- Shown only while the light theme is on
                  if not vim.g.dark_theme then show(before) end
                elseif id == "folder" then
                  folders.set(cwd, "theme", name)
                elseif id == "clear" then
                  folders.set(set_by, "theme", nil)
                  show(default)
                end -- session: shown until nvim quits, saved nowhere
              end,
            },
          })
        end)
      end,
    },
  })
end)

M.diagnostics = toggle(function() vim.diagnostic.enable(not vim.diagnostic.is_enabled()) end)

local function set_numbers(on)
  remember("numbers", on)
  vim.o.number = on -- New windows too
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.bo[vim.api.nvim_win_get_buf(win)].buftype == "" then vim.wo[win].number = on end
  end
end
M.numbers = toggle(function() set_numbers(not vim.go.number) end)

-- Transparency clears the theme's backgrounds and brightens comments, the selection and window borders to read on
-- the terminal's background
local saved
local function toggle_transparency()
  local get = function(name) return vim.api.nvim_get_hl(0, { name = name, link = false }) end
  local groups = { "Normal", "NormalNC", "NonText", "NormalFloat", "CursorLine", "SignColumn", "Comment", "Visual" }
  if saved then
    for name, hl in pairs(saved) do
      hl.default = nil -- render-markdown's own links are defaults, which wouldn't replace what's set now
      vim.api.nvim_set_hl(0, name, hl)
    end
    saved = nil
    remember("transparent", false)
    vim.g.transparent = false
    return
  end
  remember("transparent", true)
  vim.g.transparent = true
  saved = {}
  for _, name in ipairs(groups) do saved[name] = get(name) end
  for _, name in ipairs(groups) do
    if name ~= "Comment" and name ~= "Visual" then
      vim.api.nvim_set_hl(0, name, vim.tbl_extend("force", saved[name], { bg = "NONE" }))
    end
  end
  -- The statusline's background goes clear too, and so do the separators and the shaded block behind the mode name.
  -- Coloured blocks like the mode's icon keep theirs
  local function plain(name) return name:find("[Ss]ep$") or name:find("Text$") or name:find("_txt$") end
  for name, hl in pairs(vim.api.nvim_get_hl(0, {})) do
    if (name:find("^St_") or name == "StatusLine") and not hl.link and hl.bg
      and (hl.bg == saved.Normal.bg or plain(name) or name == "StatusLine") then
      saved[name] = hl
      vim.api.nvim_set_hl(0, name, vim.tbl_extend("force", hl, { bg = "NONE" }))
    end
  end
  -- Toward white on a dark theme, toward black on a light one
  local light = vim.o.background == "light"
  local function brighten(color, by)
    if not color then return end
    if light then by = -by end
    local out = 0
    for shift = 16, 0, -8 do
      out = out * 256 + math.max(math.min(bit.band(bit.rshift(color, shift), 0xff) + by, 0xff), 0)
    end
    return out
  end
  vim.api.nvim_set_hl(0, "Comment", vim.tbl_extend("force", saved.Comment, { fg = brighten(saved.Comment.fg, 0x33) }))
  vim.api.nvim_set_hl(0, "Visual", vim.tbl_extend("force", saved.Visual, { bg = brighten(saved.Visual.bg, 0x19) }))
  saved.WinSeparator = get("WinSeparator")
  vim.api.nvim_set_hl(0, "WinSeparator", vim.tbl_extend("force", saved.WinSeparator,
    { fg = brighten(saved.WinSeparator.fg, 0x33), bg = "NONE" }))
  -- The terminal only shows its own background through, so shaded blocks would be drawn solid: code blocks, headings,
  -- quotes, folds, inlay hints and the inactive statusline. Inline code is coloured instead, as its backticks are hidden
  local shaded = { "ColorColumn", "CursorColumn", "Folded", "LspInlayHint", "@markup.quote", "StatusLineNC",
    "FloatShadow", "FloatShadowThrough" }
  for _, name in ipairs(shaded) do
    saved[name] = vim.api.nvim_get_hl(0, { name = name })
    vim.api.nvim_set_hl(0, name, vim.tbl_extend("force", get(name), { bg = "NONE" }))
  end
  -- A heading's background group also colours its text. A group left with nothing set is linked back by render-markdown,
  -- which may not have set its colours yet at startup
  pcall(function() require("render-markdown.core.colors").init() end)
  for level = 1, 6 do
    local name = "RenderMarkdownH" .. level .. "Bg"
    saved[name] = vim.api.nvim_get_hl(0, { name = name })
    vim.api.nvim_set_hl(0, name, { fg = get(name).fg or saved.Normal.fg })
  end
  saved.RenderMarkdownCodeInline = vim.api.nvim_get_hl(0, { name = "RenderMarkdownCodeInline" })
  vim.api.nvim_set_hl(0, "RenderMarkdownCodeInline", { fg = get("@markup.raw").fg or get("String").fg })
end
M.transparency = toggle(function()
  toggle_transparency()
  vim.api.nvim_exec_autocmds("ColorScheme", {}) -- Focus mode's backdrop and the statusline follow it
end)

-- Each theme loaded (the picker, the light theme) keeps transparency, and tells the rest of the config (ColorScheme).
-- It runs in an ordinary window: from a popup with winhighlight (the picker previewing themes), nvim_get_hl() reads
-- Normal as the popup's background
vim.api.nvim_create_autocmd("User", {
  pattern = "NvThemeReload",
  callback = function()
    local win = vim.tbl_filter(function(w) return vim.api.nvim_win_get_config(w).relative == "" end,
      vim.api.nvim_tabpage_list_wins(0))[1]
    vim.api.nvim_win_call(win, function()
      if vim.g.transparent then
        saved = nil
        toggle_transparency()
      end
      vim.api.nvim_exec_autocmds("ColorScheme", {})
    end)
  end,
})

-- The light theme is light_theme(). Turning it off goes back to the theme from before, which
-- may be this folder's (folder-settings.json)
local function set_light(on)
  local config = require("nvconfig").base46
  if on then
    vim.g.dark_theme = vim.g.dark_theme or config.theme
    config.theme = light_theme()
  else
    config.theme = vim.g.dark_theme or config.theme
    vim.g.dark_theme = nil
  end
  require("base46").load_all_highlights()
  remember("light", on)
end
M.light = toggle(function() set_light(not vim.g.dark_theme) end)

if toggled.numbers == false then set_numbers(false) end
-- Straight away rather than on VimEnter, so the first screen drawn already has them
if toggled.light then set_light(true) end
if toggled.transparent and not vim.g.transparent then toggle_transparency() end

return M
