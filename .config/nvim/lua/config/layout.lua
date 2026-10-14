---Neovim layout: neo-tree + editor + toggleterm; pane management done in terminal (tmux/wezterm).
local M = {}

M.term_shell_id = 1
M.term_claude_id = 2

local SKIP_FT = {
  ["neo-tree"] = true,
  ["toggleterm"] = true,
  ["lazy"] = true,
  ["mason"] = true,
  ["alpha"] = true,
  ["dashboard"] = true,
  ["snacks_dashboard"] = true,
  ["trouble"] = true,
  ["Trouble"] = true,
  ["neominimap"] = true,
}

function M.is_neotree_window(win)
  win = win or vim.api.nvim_get_current_win()
  return vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "neo-tree"
end

function M.term_window_for_id(id)
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.b[vim.api.nvim_win_get_buf(win)].toggle_number == id then
      return win
    end
  end
end

function M.find_window(pred)
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if pred(win) then
      return win
    end
  end
end

function M.center_editor_win()
  local best, best_row, best_col
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local buf = vim.api.nvim_win_get_buf(win)
    if vim.bo[buf].buftype == "" and not SKIP_FT[vim.bo[buf].filetype] then
      local row, col = vim.api.nvim_win_get_position(win)
      if not best or row < best_row or (row == best_row and col < best_col) then
        best, best_row, best_col = win, row, col
      end
    end
  end
  return best
end

function M.focus_editor()
  local win = M.center_editor_win()
  if win then
    vim.api.nvim_set_current_win(win)
    return true
  end
  return false
end

function M.close_all_terminals()
  if not pcall(require, "toggleterm.terminal") then
    return
  end
  for _, term in ipairs(require("toggleterm.terminal").get_all(true)) do
    if term:is_open() then
      term:close()
    end
  end
end

function M.close_neotree()
  pcall(function()
    require("neo-tree.command").execute({ action = "close" })
  end)
end

function M.get_terminal(id, direction, size, display_name)
  local terms = require("toggleterm.terminal")
  local term = terms.get(id, true)
  if term then
    return term
  end
  return terms.Terminal:new({
    id = id,
    direction = direction,
    size = size,
    display_name = display_name,
    close_on_exit = true,
    start_in_insert = false,
  })
end

function M.open_terminal(id, direction, size, display_name)
  local term = M.get_terminal(id, direction, size, display_name)
  if not term:is_open() then
    term:open(size, direction)
  end
  return term
end

function M.smart_focus(direction)
  local ok, smart = pcall(require, "smart-splits")
  if not ok then
    return false
  end
  if direction == "down" then
    smart.move_cursor_down()
  elseif direction == "right" then
    smart.move_cursor_right()
  elseif direction == "up" then
    smart.move_cursor_up()
  elseif direction == "left" then
    smart.move_cursor_left()
  end
  return true
end

function M.toggle_neotree()
  local win = M.find_window(M.is_neotree_window)
  if win then
    if vim.api.nvim_get_current_win() == win then
      M.close_neotree()
      M.focus_editor()
    else
      vim.api.nvim_set_current_win(win)
    end
  else
    pcall(function()
      require("neo-tree.command").execute({ action = "focus", source = "filesystem" })
    end)
  end
end

function M.focus_neotree()
  -- Open (if needed) and focus the file tree. Never hides it.
  pcall(function()
    require("neo-tree.command").execute({ action = "focus", source = "filesystem" })
  end)
end

function M.toggle_neotree_show()
  -- Toggle visibility WITHOUT stealing focus: show unfocused if hidden, close if shown.
  local win = M.find_window(M.is_neotree_window)
  if win then
    M.close_neotree()
  else
    pcall(function()
      require("neo-tree.command").execute({ action = "show", source = "filesystem" })
    end)
  end
end

function M.toggle_terminal(id, direction, size, display_name)
  local win = M.term_window_for_id(id)
  if win then
    if vim.api.nvim_get_current_win() == win then
      require("toggleterm").toggle(id)
      M.focus_editor()
    else
      vim.api.nvim_set_current_win(win)
    end
  else
    local editor = M.center_editor_win()
    if editor then
      vim.api.nvim_set_current_win(editor)
    end
    M.open_terminal(id, direction, size, display_name)
    vim.schedule(function()
      local new_win = M.term_window_for_id(id)
      if new_win then
        vim.api.nvim_set_current_win(new_win)
      end
    end)
  end
end

function M.toggle_shell()
  M.toggle_terminal(M.term_shell_id, "horizontal", 15, "Shell")
end

function M.toggle_claude()
  M.toggle_terminal(
    M.term_claude_id,
    "vertical",
    math.max(28, math.floor(vim.o.columns * 0.2)),
    "Claude"
  )
end

function M.editor_buffers()
  local bufs = {}
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf)
      and vim.api.nvim_buf_is_loaded(buf)
      and vim.bo[buf].buflisted
    then
      local ft = vim.bo[buf].filetype
      if vim.bo[buf].buftype == "" and not SKIP_FT[ft] then
        local info = vim.fn.getbufinfo(buf)[1]
        bufs[#bufs + 1] = { buf = buf, lastused = info and info.lastused or 0 }
      end
    end
  end
  table.sort(bufs, function(a, b)
    return a.lastused > b.lastused
  end)
  local out = {}
  for i, entry in ipairs(bufs) do
    out[i] = entry.buf
  end
  return out
end

function M.goto_buffer_slot(n)
  -- Resolve slot n from bufferline's rendered order so the number shown on a
  -- buffer is the same n that jumps to it. Fall back to the MRU list if
  -- bufferline isn't loaded.
  local buf
  local ok, bufferline = pcall(require, "bufferline")
  if ok then
    local elements = bufferline.get_elements().elements
    buf = elements[n] and elements[n].id
  end
  buf = buf or M.editor_buffers()[n]
  if not buf then
    return
  end
  if not vim.api.nvim_buf_is_loaded(buf) then
    vim.api.nvim_buf_load(buf)
  end
  local win = vim.fn.bufwinid(buf)
  if win > 0 and vim.api.nvim_win_is_valid(win) then
    vim.api.nvim_set_current_win(win)
  else
    M.focus_editor()
    vim.api.nvim_set_current_buf(buf)
  end
end

function M.apply_nvim_layout()
  M.close_all_terminals()
  M.close_neotree()

  vim.cmd("only")
  if #vim.fn.argv() == 0 then
    pcall(vim.cmd, "enew")
  end

  pcall(function()
    require("neo-tree.command").execute({ action = "show", source = "filesystem" })
  end)

  M.focus_editor()
end

function M.apply_default_layout()
  local skip = vim.g.started_with_layout
  if skip == false or skip == 0 then
    return
  end

  vim.schedule(function()
    M.apply_nvim_layout()
  end)
end

function M.reset_layout()
  M.apply_default_layout()
end

return M
