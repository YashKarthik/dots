vim.opt.termguicolors = true
vim.opt.background    = "light"

vim.opt.scrolloff  = 15
vim.opt.sidescroll = 10

vim.opt.belloff   = "all"
vim.opt.incsearch = true
vim.opt.hlsearch  = true

vim.opt.foldmethod = "manual"
vim.opt.wrap       = false
vim.opt.textwidth  = 100

-- wrap in quickfix list
vim.api.nvim_create_autocmd("FileType", {
  pattern = "qf",
  command = "setlocal wrap",
})

vim.opt.completeopt = { "menu", "menuone", "noselect", "noinsert", "preview" }
vim.opt.shortmess:append("c")

vim.opt.splitbelow = true
vim.opt.splitright = true

vim.opt.number         = true
vim.opt.relativenumber = true
vim.opt.cursorline     = true
vim.opt.cursorcolumn   = true
vim.opt.linespace      = 5
vim.opt.cmdheight      = 1
vim.opt.winborder      = "rounded"
vim.opt.showtabline    = 1

vim.opt.conceallevel  = 0
vim.opt.concealcursor = "n"

vim.opt.timeoutlen = 500

vim.opt.tabstop     = 2
vim.opt.softtabstop = 2
vim.opt.shiftwidth  = 2
vim.opt.expandtab   = true
vim.opt.cindent     = true

vim.opt.swapfile = false
vim.opt.backup   = false
vim.opt.undodir  = vim.fn.expand("~/.vim/undodir")
vim.opt.undofile = true

vim.opt.shell = "/bin/zsh"

vim.api.nvim_create_autocmd("TermOpen", {
  command = "setlocal nonumber norelativenumber",
})

vim.go.cmdheight = 0
