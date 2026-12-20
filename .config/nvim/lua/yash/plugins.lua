require('lazy').setup({

    -- colorscheme
    {
        'maxmx03/solarized.nvim',
        lazy = false,
        priority = 1000,
        opts = {
            -- Mapped from VS Code's "Solarized (light)" token colors
            on_highlights = function(c)
                return {
                    Comment = { fg = c.base1, italic = true },
                    String = { fg = c.cyan },
                    Character = { fg = c.orange },
                    Number = { fg = c.magenta },
                    Float = { fg = c.magenta },
                    Boolean = { fg = c.yellow },
                    Constant = { fg = c.yellow },
                    Identifier = { fg = c.blue },
                    Function = { fg = c.blue },
                    Statement = { fg = c.green },
                    Keyword = { fg = c.green },
                    Conditional = { fg = c.green },
                    Repeat = { fg = c.green },
                    Exception = { fg = c.green },
                    Operator = { fg = c.green },
                    PreProc = { fg = c.yellow },
                    Include = { fg = c.orange },
                    Type = { fg = c.orange },
                    StorageClass = { fg = c.base01, bold = true },
                    Structure = { fg = c.orange },
                    Special = { fg = c.red },
                    SpecialChar = { fg = c.red },
                    Tag = { fg = c.blue },
                    Delimiter = { fg = c.base1 },

                    ['@variable'] = { fg = c.blue },
                    ['@variable.builtin'] = { fg = c.yellow },
                    ['@variable.parameter'] = { fg = c.violet },
                    ['@variable.member'] = { fg = c.base00 },
                    ['@property'] = { fg = c.base00 },
                    ['@constant'] = { fg = c.orange },
                    ['@constant.builtin'] = { fg = c.yellow },
                    ['@module'] = { fg = c.orange },
                    ['@string.regexp'] = { fg = c.red },
                    ['@string.escape'] = { fg = c.red },
                    ['@type'] = { fg = c.orange },
                    ['@type.builtin'] = { fg = c.green },
                    ['@constructor'] = { fg = c.orange },
                    ['@attribute'] = { fg = c.violet },
                    ['@function.builtin'] = { fg = c.blue },
                    ['@function.call'] = { fg = c.cyan, bold = true },
                    ['@function.method'] = { fg = c.blue },
                    ['@function.method.call'] = { fg = c.cyan, bold = true },
                    ['@keyword.function'] = { fg = c.base01, bold = true },
                    ['@keyword.type'] = { fg = c.base01, bold = true },
                    ['@keyword.return'] = { fg = c.green },
                    ['@keyword.import'] = { fg = c.orange },
                    ['@punctuation.bracket'] = { fg = c.base1 },
                    ['@punctuation.delimiter'] = { fg = c.base1 },
                    ['@tag'] = { fg = c.blue },
                    ['@tag.attribute'] = { fg = c.base1 },
                    ['@tag.delimiter'] = { fg = c.base1 },
                    ['@markup.heading'] = { fg = c.blue, bold = true },
                    ['@markup.raw'] = { fg = c.cyan },
                    ['@markup.list'] = { fg = c.yellow },
                    ['@markup.quote'] = { fg = c.green },
                    ['@markup.strong'] = { fg = c.magenta, bold = true },
                    ['@markup.italic'] = { fg = c.magenta, italic = true },

                    ['@lsp.type.class'] = { fg = c.orange },
                    ['@lsp.type.type'] = { fg = c.orange },
                    ['@lsp.type.namespace'] = { fg = c.orange },
                    ['@lsp.type.parameter'] = { fg = c.violet },
                    ['@lsp.type.function'] = { fg = c.cyan, bold = true },
                    ['@lsp.type.method'] = { fg = c.blue },
                    ['@lsp.type.property'] = { fg = c.base00 },
                }
            end,
        },
        config = function(_, opts)
            vim.o.termguicolors = true
            vim.o.background = 'light'
            require('solarized').setup(opts)
            vim.cmd.colorscheme 'solarized'
        end,
    },

    -- ui
    {
        'lukas-reineke/indent-blankline.nvim',
        config = function()
            require('ibl').setup({
                indent = { char = '·' },
                scope = { enabled = false },
            })
        end,
    },
    { 'folke/twilight.nvim', config = function() require('twilight').setup() end },
    { 'catgoose/nvim-colorizer.lua', config = function() require('colorizer').setup() end },
    {
        'winston0410/range-highlight.nvim',
        dependencies = { 'winston0410/cmd-parser.nvim' },
        config = function() require('range-highlight').setup() end,
    },
    {
        'nvim-lualine/lualine.nvim',
        dependencies = { 'nvim-tree/nvim-web-devicons', lazy = true },
    },

    -- utils
    'folke/which-key.nvim',
    { 'windwp/nvim-autopairs', config = function() require('nvim-autopairs').setup() end },

    -- fuzzy finder
    {
        'nvim-telescope/telescope.nvim',
        dependencies = { 'nvim-lua/plenary.nvim' },
        branch = 'master',
    },

    -- treesitter
    { 'nvim-treesitter/nvim-treesitter', branch = 'main', build = ':TSUpdate' },
    'nvim-treesitter/nvim-treesitter-context',
    { 'nvim-treesitter/nvim-treesitter-textobjects', branch = 'main', dependencies = 'nvim-treesitter/nvim-treesitter' },
    {
        'stevearc/aerial.nvim',
        opts = {},
        dependencies = { 'nvim-treesitter/nvim-treesitter', 'nvim-tree/nvim-web-devicons' },
        config = function()
            require('aerial').setup({
                on_attach = function(bufnr)
                    vim.keymap.set('n', '<leader>an', '<cmd>AerialNavOpen<CR>', { buffer = bufnr })
                end,
            })
        end,
    },

    -- git
    {
        'lewis6991/gitsigns.nvim',
        config = function()
            require('gitsigns').setup({
                on_attach = function(bufnr)
                    local gs = require('gitsigns')
                    local function map(lhs, rhs, desc)
                        vim.keymap.set('n', lhs, rhs, { buffer = bufnr, desc = desc })
                    end
                    map(']h', function() gs.nav_hunk('next') end, 'Next hunk')
                    map('[h', function() gs.nav_hunk('prev') end, 'Previous hunk')
                    map('<leader>gs', gs.stage_hunk, 'Stage hunk')
                    map('<leader>gr', gs.reset_hunk, 'Reset hunk')
                    map('<leader>gp', gs.preview_hunk, 'Preview hunk')
                    map('<leader>gb', gs.blame_line, 'Blame line')
                end,
            })
        end,
    },
    'tpope/vim-fugitive',

    -- python REPL (disabled; OCaml uses lua/yash/ocaml_repl.lua)
    { 'Vigemus/iron.nvim', enabled = false },

    -- completion
    'neovim/nvim-lspconfig',
    'hrsh7th/nvim-cmp',
    'hrsh7th/cmp-nvim-lsp',
    'hrsh7th/cmp-buffer',
    'hrsh7th/cmp-path',
    'hrsh7th/cmp-cmdline',
    'saadparwaiz1/cmp_luasnip',
    {
        'L3MON4D3/LuaSnip',
        version = 'v2.*',
        config = function()
            require('luasnip.loaders.from_vscode').lazy_load()
        end,
    },
    'rafamadriz/friendly-snippets',
    'onsails/lspkind.nvim',

    -- (system)verilog LSP: downloads the lazyverilog-lsp server on first use
    {
        'lazyverilog/LazyVerilog',
        submodules = false,
        ft = { 'systemverilog', 'verilog' },
        config = function()
            require('lazyverilog').setup({
                capabilities = require('cmp_nvim_lsp').default_capabilities(),
            })
        end,
    },

    -- linting
    'mfussenegger/nvim-lint',

    -- debugging
    'nvim-neotest/nvim-nio',
    'mfussenegger/nvim-dap',
    'mfussenegger/nvim-dap-python',
    'rcarriga/nvim-dap-ui',
    'theHamsta/nvim-dap-virtual-text',
    'nvim-telescope/telescope-dap.nvim',
    { 'kevinhwang91/nvim-bqf', ft = 'qf', config = function()
        require('bqf').setup({ preview = { wrap = true } })
    end },

    {
        "karb94/neoscroll.nvim",
        config = function()
            local neoscroll = require("neoscroll")
            neoscroll.setup({ easing = "quadratic" })

            local function wheel(lines)
                return function()
                    neoscroll.scroll(lines, { move_cursor = false, duration = 80 })
                end
            end
            vim.keymap.set({ "n", "v", "x" }, "<ScrollWheelUp>", wheel(-5))
            vim.keymap.set({ "n", "v", "x" }, "<ScrollWheelDown>", wheel(5))
        end,
    },

    -- Verilog-only LSP (no SystemVerilog filetype attached)
    {
        'lazyverilog/LazyVerilog',
        submodules = false,
        ft = { 'verilog' },
        config = function()
            require('lazyverilog').setup({
                filetypes = { 'verilog' },
            })
        end,
    },

    {
        "folke/todo-comments.nvim",
        dependencies = { "nvim-lua/plenary.nvim" },
        opts = {}
    }

})
