-- Neovim 0.11+ already provides: K (hover), grn (rename), gra (code action),
-- grr (references), gri (implementation), grt (type definition), gO (symbols),
-- <C-s> (insert-mode signature help), [d / ]d (diagnostics) and <C-w>d (float).
-- Only the gaps are filled in here.

vim.diagnostic.config({
    severity_sort = true,
    float = { border = 'rounded', source = true },
})

vim.keymap.set('n', '<leader>e', vim.diagnostic.open_float, { desc = 'Line diagnostics' })
vim.keymap.set('n', '<leader>q', vim.diagnostic.setqflist, { desc = 'Diagnostics to quickfix' })

vim.api.nvim_create_autocmd('LspAttach', {
    callback = function(ev)
        local function map(lhs, rhs, desc)
            vim.keymap.set('n', lhs, rhs, { buffer = ev.buf, desc = desc })
        end

        map('gd', vim.lsp.buf.definition, 'Go to definition')
        map('gD', function()
            vim.cmd('vsplit')
            vim.lsp.buf.definition()
        end, 'Definition in vsplit')
        map('gy', vim.lsp.buf.type_definition, 'Go to type definition')
        map('gK', vim.lsp.buf.signature_help, 'Signature help')

        map('<leader>lf', function() vim.lsp.buf.format({ async = true }) end, 'Format buffer')
        map('<leader>lr', vim.lsp.buf.rename, 'Rename symbol')
        map('<leader>la', vim.lsp.buf.code_action, 'Code action')
        map('<leader>lh', function()
            local enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = ev.buf })
            vim.lsp.inlay_hint.enable(not enabled, { bufnr = ev.buf })
        end, 'Toggle inlay hints')
        map('<leader>lR', '<cmd>LspRestart<CR>', 'Restart LSP')
    end,
})

vim.lsp.config('*', {
    capabilities = require('cmp_nvim_lsp').default_capabilities(),
})

vim.lsp.enable({ 'clangd', 'rust_analyzer', 'ty', 'ocamllsp' })
