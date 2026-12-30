local M = {}

local BORDER = "%#TerminalBorder#%{repeat('─', &columns)}"
local terminal_buf

local toggle

local function start_shell()
  local buf = terminal_buf
  vim.fn.jobstart(vim.o.shell, {
    term = true,
    cwd = vim.fs.root(vim.fn.getcwd(), ".git") or vim.fn.getcwd(),
    on_exit = function()
      if vim.api.nvim_buf_is_valid(buf) then
        vim.api.nvim_buf_delete(buf, { force = true })
      end
    end,
  })
  vim.keymap.set("t", "<C-q>", toggle, { buffer = buf, desc = "Close bottom terminal" })
end

toggle = function()
  local win = terminal_buf and vim.fn.bufwinid(terminal_buf) or -1
  if win ~= -1 then
    if win == vim.api.nvim_get_current_win() then
      vim.cmd.wincmd("p")
    end
    vim.api.nvim_win_close(win, false)
    return
  end

  local is_new = not (terminal_buf and vim.api.nvim_buf_is_valid(terminal_buf))
  if is_new then
    terminal_buf = vim.api.nvim_create_buf(false, true)
  end

  win = vim.api.nvim_open_win(terminal_buf, true, {
    split = "below",
    win = -1,
    height = math.floor(vim.o.lines * 0.3),
  })
  vim.wo[win].winbar = BORDER
  vim.wo[win].statusline = BORDER

  if is_new then
    start_shell()
  end
  vim.cmd.startinsert()
end

function M.setup()
  vim.api.nvim_set_hl(0, "TerminalBorder", { fg = "#444444", bg = "none" })

  vim.keymap.set("n", "<leader>t", toggle, { desc = "Toggle bottom terminal" })
  vim.keymap.set("t", "<Esc>", "<C-\\><C-n>", { desc = "Terminal normal mode" })
end

return M
