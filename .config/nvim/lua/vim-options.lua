-- Global Neovim settings

-- Tabs & indentation
vim.opt.expandtab = true
vim.opt.shiftwidth = 4
vim.opt.tabstop = 4
vim.opt.softtabstop = 4
vim.opt.autoindent = true
vim.opt.smartindent = true

-- Search
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.hlsearch = true
vim.opt.incsearch = true

-- UI
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.wrap = true
vim.opt.linebreak = true
vim.opt.list = true
vim.opt.listchars = "tab:▸ ,trail:·,extends:»,precedes:«,nbsp:⍙"
vim.opt.signcolumn = "yes"

-- Cursor line (no column highlighting)
vim.opt.cursorline = true

-- CursorLine: underline (not row highlight)
vim.api.nvim_set_hl(0, "CursorLine", { underline = true })

-- Gutter: show the absolute and relative line number on every line.
-- %s keeps the sign column (git and diagnostics).
-- <leader>tn toggles both numbers together. Off turns number options off too,
-- because Neovim reserves 'numberwidth' columns while 'number' is on.
-- <leader>ta toggles the absolute number. Off drops its column, and numberwidth
-- of 1 lets the gutter shrink to the relative number's width.
vim.g.absolute_numbers = true
vim.opt.numberwidth = 1

function _G.dual_statuscolumn()
  -- Windows without line numbers (Neo-tree, terminals) keep just the sign column.
  if not (vim.wo.number or vim.wo.relativenumber) then
    return "%s"
  end
  local hl = vim.v.relnum == 0 and "%#CursorLineNr#" or "%#LineNr#"
  local absolute = vim.g.absolute_numbers and ("%3d "):format(vim.v.lnum) or ""
  return "%s" .. hl .. absolute .. ("%2d "):format(vim.v.relnum)
end
vim.opt.statuscolumn = "%!v:lua.dual_statuscolumn()"

-- Neovim recalculates the gutter width only when a 'number' option is set.
-- Setting it off and back on in every window forces that recalculation.
local function refresh_gutter()
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local on = vim.wo[win].number
    vim.wo[win].number = not on
    vim.wo[win].number = on
  end
end

vim.keymap.set("n", "<leader>ta", function()
  vim.g.absolute_numbers = not vim.g.absolute_numbers
  refresh_gutter()
end, { desc = "Toggle absolute line numbers" })

local function set_line_numbers(on)
  vim.o.number = on
  vim.o.relativenumber = on
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local buf = vim.api.nvim_win_get_buf(win)
    if vim.bo[buf].filetype ~= "neo-tree" and vim.bo[buf].buftype ~= "terminal" then
      vim.wo[win].number = on
      vim.wo[win].relativenumber = on
    end
  end
end

vim.keymap.set("n", "<leader>tn", function()
  set_line_numbers(not vim.wo.number)
end, { desc = "Toggle line numbers" })

-- Windows that shouldn't get the dual-number gutter: blank it and turn numbers off.
vim.api.nvim_create_autocmd({ "FileType", "BufWinEnter", "WinEnter" }, {
  callback = function()
    if vim.bo.filetype == "neo-tree" or vim.bo.buftype == "terminal" then
      vim.opt_local.statuscolumn = ""
      vim.opt_local.number = false
      vim.opt_local.relativenumber = false
    end
  end,
})

-- Mouse support (all modes)
vim.opt.mouse = "a"

-- Undo persistence
vim.opt.undofile = true
vim.opt.undodir = vim.fn.stdpath("config") .. "/undo"

-- Performance (lazyredraw is off: noice.nvim warns it causes issues)
vim.opt.updatetime = 300
vim.opt.timeoutlen = 1000
vim.opt.ttimeoutlen = 10

-- Formatting & layout
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.scrolloff = 8
vim.opt.sidescrolloff = 8

-- Clipboard
vim.opt.clipboard = "unnamedplus"

-- ============================================================================
-- Format on save infrastructure
-- ============================================================================
-- conform.lua handles format_on_save autocommand.
-- This sets up the buffer flag for "save without formatting" via <leader>wn

local format_on_save_group = vim.api.nvim_create_augroup("FormatOnSave", { clear = true })

-- Keybindings for formatting control
vim.keymap.set("n", "<leader>wn", function()
  vim.b._skip_format_next_write = true
  vim.cmd("write")
  vim.b._skip_format_next_write = false
end, { noremap = true, silent = true, desc = "Save without formatting" })

vim.keymap.set("n", "<leader>wf", function()
  require("conform").format()
  vim.cmd("write")
end, { noremap = true, silent = true, desc = "Format and save" })

-- Transparency is always on; no focus-based dimming needed
