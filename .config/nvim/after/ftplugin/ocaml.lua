-- ocamlformat / OCaml convention: 2 spaces
vim.opt_local.tabstop = 2
vim.opt_local.softtabstop = 2
vim.opt_local.shiftwidth = 2
vim.opt_local.expandtab = true
vim.opt_local.commentstring = '(* %s *)'

-- switch between .ml and .mli (command is provided by ocamllsp's lspconfig)
vim.keymap.set('n', '<leader>ls', '<cmd>LspOcamllspSwitchImplIntf<CR>',
    { buffer = true, desc = 'Switch .ml/.mli' })

-- utop in a minimized Rex float. dune, menhir and ocamllex ftplugins also source this file.
if vim.bo.filetype == 'ocaml' then
    local repl = require('yash.ocaml_repl')
    vim.keymap.set('x', '<leader>rc', repl.send_visual, { buffer = true, desc = 'Send selection to utop' })
    vim.keymap.set('n', '<leader>rc', repl.send_phrase, { buffer = true, desc = 'Send phrase to utop' })
    vim.keymap.set('n', '<leader>rl', function()
        vim.api.nvim_buf_clear_namespace(0, repl.namespace, 0, -1)
    end, { buffer = true, desc = 'Clear utop output' })
    vim.keymap.set('n', '<leader>rq', repl.interrupt, { buffer = true, desc = 'Interrupt utop' })
    vim.keymap.set('n', '<leader>rR', repl.restart, { buffer = true, desc = 'Restart utop' })
end
