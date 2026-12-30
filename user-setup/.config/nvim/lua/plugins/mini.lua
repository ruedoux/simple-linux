local M = {}

function M.setup()
  require("mini.ai").setup({})
  require("mini.comment").setup({})
  require("mini.move").setup({})
  require("mini.surround").setup({})
  require("mini.cursorword").setup({})
  require("mini.indentscope").setup({})
  require("mini.pairs").setup({})
  require("mini.trailspace").setup({})
  require("mini.bufremove").setup({})
  require("mini.notify").setup({})
  require("mini.icons").setup({})

  require("mini.diff").setup({
    view = {
      style = "sign",
      signs = { add = "▎", change = "▎", delete = "▎" },
    },
  })

  require("mini.git").setup({})
  require("mini.statusline").setup({})
  vim.api.nvim_create_autocmd("FileType", {
    pattern = "NvimTree",
    callback = function(args) vim.b[args.buf].ministatusline_disable = true end,
  })
end

return M
