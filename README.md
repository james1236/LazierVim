# LazierVim

A Neovim config building on what I liked from LazyVim and cutting the rest. This is a cleaned up version of my config rather than a distro.

This config leaves out which-key, buffer tabs, the file tree sidebar, and notification popups, using UI and plugins sparingly. Leader keys are only one press after space, and it extends 
nvim itself to handle plugin management, completion, diff view, floating terminal, and automatic sessions. Error messages on misinputs are less intrusive and unnecessary ones have been silenced.

Plugins are used where nvim's features weren't enough, with Mason for language servers, fzf-lua for fuzzy search, oil for folder view, and other essentials. They don't need to be lazy-loaded as performance is similar to LazyVim. 

There are 98 themes from base46 which work with transparency and can be applied per folder.

![themes](docs/themes.png)

The status line can integrate with tmux to show your window list.

Instead of using sign columns, git signs fit into the existing space and line numbers are coloured by diagnostic. For navigation, I have set my PC to use fast key repeat and the config keeps the cursor near the middle of the screen after large vertical movements. These combined avoid the need for relative line numbers.

The folder view improves on oil.nvim, showing the current path, git tracking, and change indicators, and asking to confirm any changes when hidden. This view is unlike a file tree sidebar which stays on screen and needs [managing](http://vimcasts.org/blog/2013/01/oil-and-vinegar-split-windows-and-project-drawer/) (width, folds, scroll position, target window). `-` makes the current window instead show its file's folder view, with `hjkl` navigation of the folder hierarchy, `Ctrl+o` to go back, and the usual vim keys to add, rename and delete files as lines. Pressing `l` to go into a file switches to showing it in that same window. 

![quit](docs/quit.png)

A confirmation box is used for unsaved change situations across nvim, also warning about quitting any running `:terminal`. Automatic formatting on save is disabled but can be run manually with `Space =`.

`Space Space` shows a cheat sheet of all custom keys with the overridden nvim keys marked in yellow.
There are toggles for the UI including Zoom, Focus mode, Light theme, Transparency, Line numbers, Diagnostics and Notepad mode.

![cheatsheet](docs/cheatsheet.png)

This is a rough comparison with LazyVim, set up with the same language servers:

| | LazyVim | This config |
|---|---|---|
| Plugins | 38 | 12 |
| Lines of lua, including plugins | 424,000 | 227,000 |
| Key bindings added | 398 | 106 |
| Commands added | 73 | 29 |
| Kinds of popups, panels, bars and columns | 29 | 19 |
| Startup, opening a file | 150 ms | 120 ms |
| Startup, no file | 30 ms | 90 ms |

## Install

Requires Neovim 0.13+, a Nerd Font, `git`, `curl`, `unzip`, a C compiler, `fd`, `rg`, `fzf` and the `tree-sitter` CLI
0.26.1+ (from a package manager, not npm). Optional: `node` and `npm` for Copilot and the Bash, HTML, JSON, Python and
TypeScript language servers, and `grip` for the Markdown preview.

To try it without touching your own config:

```sh
git clone https://github.com/james1236/LazierVim ~/.config/nvim-try
NVIM_APPNAME=nvim-try nvim
```

If you want to install:

```sh
mv ~/.config/nvim ~/.config/nvim.bak
git clone https://github.com/james1236/LazierVim ~/.config/nvim
nvim
```

<details>
<summary><b>Differences from plain Neovim</b></summary>

**Keys**
- `Space` is the leader key
- `{` and `}` scroll half a page and centre the cursor, and `(` and `)` jump by paragraph (also in visual mode and
  after an operator, as in `d)`)
- `n`, `N`, `G`, `Ctrl+o` and `Ctrl+i` centre the cursor on the screen
- `j` and `k` move by display line (`gj`, `gk`) unless given a count
- `Esc` also hides the search highlights, in normal mode and when leaving insert mode
- `Enter` or `Ctrl+m` saves the file
- `C` replaces the whole line, keeping its indent (`cc`)
- `-` opens the file's folder
- `q` does nothing, apart from closing help, the quickfix list and similar windows. `Alt+q` starts and stops
  recording a macro, always into `q`, and `@@` plays the last macro played. `q=` (multicursor follow mode) still works
- `<` and `>` in visual mode keep the selection
- `I` and `A` on lines selected with `V` insert on every line
- `ig` is the whole file (`vig`, `yig`, `cig`)
- `cd` renames the symbol under the cursor, and `gr` lists its references in place of Neovim's `grr`, `grn` and other
  `gr` keys
- `gd`, `gI`, `gy` and `K` go through the language server
- `gb` shows git blame
- `yc` duplicates the line and comments out the original
- `Alt+j` and `Alt+k` move the line or selection
- `Ctrl+h/j/k/l` move between splits
- `Ctrl+g` shows the full path
- `Ctrl+w m` and `Ctrl+w M` make the window 30 or 60 columns wide
- `\` opens a floating terminal
- `Up` and `Down` move through the `:` completion menu instead of accepting the selected item

**Quitting and closing**
- `Space q`, `:q`, `:qa`, `:wq`, `:x`, `:wqa`, `:bd`, `:bw`, `:restart` and `ZR` ask about unsaved changes and
  running programs in a list. `y` or `n` answers the top item, `a` is yes to all, `d` is no to all and `c` cancels
- `:q!` and `ZQ` don't ask about the current file, and only ask about other files when closing the last window

**Saving**
- Saving writes exactly what you typed: no format on save (`Space =` formats), `.editorconfig` only sets the indent, a
  missing newline at the end isn't added, and language servers don't edit the file as it saves
- Undo history is kept between sessions

**Editing**
- Indents are 2 spaces, and `>` rounds to a multiple of the indent
- `o`, `O`, `Enter` and `Ctrl+m` after a comment don't start another comment line
- Yanks and pastes don't use the system clipboard (`Space y` and `Space p` do), and are highlighted for a moment
- Searches ignore case unless the search has a capital letter, and `:grep` uses ripgrep
- `Ctrl+v` blocks can go past the end of a line
- Completion pops up as you type, with nothing selected until `Ctrl+n` or `Ctrl+p`, so `Enter` is always a new line

**Screen**
- Line numbers and current-line highlighting are on, and `scrolloff` is 13
- `wrap` is off, and wrapped lines break at words (`linebreak`)
- Indent guides are shown, and trailing spaces aren't marked
- Folds come from treesitter and start open
- Markup such as Markdown's backticks and link targets is concealed
- One statusline for all windows, no mode message or `showcmd`, and the command line only shows while typing a command
- New splits open to the right and below without scrolling the other windows
- Splits are equalised when the terminal is resized
- The tab line only shows with two or more tabs, and closing a tab goes to the last used one
- Diagnostics are sorted by severity, and show their source when a file has diagnostics from more than one
- Messages show on the bottom line for a few seconds with no "Press ENTER" prompt, and errors from mistyped keys are
  grey

**Files**
- Files open at the last cursor position
- Files changed outside Neovim reload. Unsaved changes and leftover swap files are asked about in a confirmation box
- The jump list (`Ctrl+o`, `Ctrl+i`) is saved and opened with the working folder's session
- No remote plugins are used, so the Python, Node, Perl and Ruby providers are off

</details>

<details>
<summary><b>Features</b></summary>

**Cheat sheet** (`Space Space`)
- `n` and `c` switch to useful built-in keys and `:` commands, `/` searches, and `m` marks a line in yellow

**Searching** (fzf-lua, in a floating window with a preview)
- `Space f` lists open files by last use, then recently opened files, then the rest by folder depth. Hidden files are
  included, and `.git` and `node_modules` are left out
- `Space b` lists buffers by last use, `Space g` greps (for the selection in visual mode), `Space *` greps the word under
  the cursor, and `Space '` resumes the last search
- `Space s` and `Space S` search symbols in the file and the project, `Space d` lists the file's diagnostics, and
  `Space D` puts every open file's diagnostics in the quickfix list
- `Space i` searches Neovim's help, and `Space M` searches the man pages of every installed program. `Space K` searches
  keys and previews where each one is set, and `Enter` opens that line
- In a search, `Ctrl+q` sends the results to the quickfix list, `Ctrl+u` clears the query, `Shift+Up/Down` scroll the
  preview, `F2` makes it fullscreen, `F4` hides the preview, and `F1` lists the other keys

**Code**
- Language servers installed by Mason for Bash, C and C++, CMake, HTML, JSON, Lua, Markdown, Python, TypeScript and
  Copilot
- Go to definition (`gd`), references (`gr`), implementation (`gI`), type (`gy`), hover (`K`), rename (`cd`), code
  actions (`Space c`) and formatting (`Space =`)
- In C and C++, code in an inactive `#if` keeps its highlighting, and `gd` and `K` still work there by searching the
  project for the name
- `Ctrl+y` accepts a completion and adds its import or expands its snippet
- References to the symbol under the cursor are highlighted after a pause
- Copilot suggestions show as grey text. `Alt+l` accepts, and `Alt+]` and `Alt+[` cycle through them. `:Copilot disable`
  turns it off, and `"copilot": false` in `folder-settings.json` turns it off for a folder
- Treesitter parsers for 24 languages, installed on the first start
- TODO, FIXME, HACK and NOTE are highlighted, and hex colours are shown in their colour
- To open fast, files over 1 MB skip treesitter
- Markdown is rendered in the buffer, and `Space G` opens a GitHub-style preview in the browser (grip)
- Neovim's built-in undo tree is loaded (`:Undotree`)

**Git**
- Git signs show beside the line numbers, and the statusline shows the branch and change counts
- `Space o` diffs the file against its staged or committed version, and `gb` shows blame

**Folders** (oil.nvim)
- Folders open as editable buffers, hidden files included. Editing a name renames the file, deleting a line deletes it,
  a new line creates a file (or a folder, when it ends in `/`), and cutting and pasting lines moves files. `Enter` lists
  the changes and `y` applies them
- `h` goes up a folder, `j` and `k` move down and up, `l` opens the entry under the cursor, `-` goes back to the file
  you came from, and `q` closes the folder
- Deleted files are listed below the folder, crossed out, and a deleted folder shows how many files it contains
- Undo history is kept when a folder's edits are discarded
- Renaming a file updates the imports that refer to it, when the language server supports it

**Files and windows**
- Each folder's session is saved when Neovim quits or loses focus, and restored when Neovim starts without a file.
  `Space Q` deletes the session, and starting Neovim on a file skips it
- `Space a` goes to the previous buffer, and `Space x` closes a buffer without closing its window
- `Space h` splits side by side and `Space v` above and below, `Space w` closes a split, and `Space z` zooms one
- Focus mode (`Space k`) shows only the current file, 120 columns wide in the middle of the screen, with the status bar hidden
- Popups don't stack, and the cursor can't be moved to other windows when one is open
- `Space m` opens the message history in a buffer
- When there's no file or session to open, a start screen shows Neovim's logo and a few random keys

**Terminal**
- `\` toggles a floating terminal, which keeps running while hidden. In the terminal, `Esc` goes to normal mode, and
  `Ctrl+\` or `Alt+\` types a `\`
- `Space R` sets the folder's run command, and `Space r` runs it in the terminal, after stopping what was running and
  asking about unsaved files. Subfolders use their parent's command

**Looks**
- `Space uC` previews and picks one of base46's themes, for this folder, as the default, or until Neovim quits.
  `Space ub` switches to the last light theme picked
- The light theme, transparency, line number and diagnostics toggles are kept between sessions, and show an icon in the
  statusline while they differ from the default
- Transparency also brightens comments, the selection and borders, and clears the statusline's background
- `Space n` turns on notepad mode for this folder. Lines wrap at words, spelling is checked, line numbers and Copilot
  are off, and `0`, `^`, `$`, `Home`, `End`, `Up` and `Down` move by display line
- The statusline shows the mode, the file's icon, folder and name, unsaved changes, diagnostics, git, macro recording,
  language server progress, Copilot, the language servers, the cursor position and a clock
- `Space F` makes the code fall apart (cellular-automaton)

**In tmux**
- `Ctrl+h/j/k/l` move between splits and on into the next tmux pane at the edge, also from popups and search windows
- When tmux's status bar is off (`set -g status off`), the statusline shows tmux's window list in the centre, and the
  session name when there's more than one session. Clicking a window switches to it, `Ctrl+click` swaps it with the
  current window, and `Alt+click` moves the current window to its place

**Other machines**
- Without a clipboard tool such as `wl-copy` or `xclip`, `Space y` copies through the terminal (OSC 52)
- Node installed with nvm is found even when Neovim isn't started from a shell

</details>

Included plugins: [fzf-lua](https://github.com/ibhagwan/fzf-lua), [oil.nvim](https://github.com/stevearc/oil.nvim), [nvim-treesitter](https://github.com/nvim-treesitter/nvim-treesitter), [nvim-lspconfig](https://github.com/neovim/nvim-lspconfig), [mason.nvim](https://github.com/mason-org/mason.nvim), [mason-lspconfig.nvim](https://github.com/mason-org/mason-lspconfig.nvim), [gitsigns.nvim](https://github.com/lewis6991/gitsigns.nvim), [base46](https://github.com/NvChad/base46), [render-markdown.nvim](https://github.com/MeanderingProgrammer/render-markdown.nvim), [mini.hipatterns](https://github.com/nvim-mini/mini.hipatterns), [nvim-web-devicons](https://github.com/nvim-tree/nvim-web-devicons), [cellular-automaton.nvim](https://github.com/Eandrju/cellular-automaton.nvim)

## Local folder

Optional: for changes that only suit one machine or you would rather keep apart from the config so you can pull without
conflicts, copy `local-example` to `lua/local`, which is gitignored.

```sh
cp -rn ~/.config/nvim/local-example/. ~/.config/nvim/lua/local
```

`lua/local/init.lua` is loaded last so it can replace the config's keys. `lua/local/folder-settings.json`
is automatically created when saving folder specific settings.

```json
{
  "~/dotfiles": {"theme": "bearded-arc", "run": "./install.sh"},
  "~/notes": {"copilot": false},
  "~/esp32-c3": {"clangd": ["~/esp-idf/esp-clang/bin/clangd", "--background-index"]}
}
```
