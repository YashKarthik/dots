local parsers = { 'c', 'cpp', 'rust', 'python', 'lua', 'vim', 'vimdoc', 'markdown', 'markdown_inline', 'systemverilog',
    'ocaml', 'ocaml_interface', 'ocamllex', 'menhir' }

-- nvim-treesitter (main branch) only installs parsers; highlighting is native
require('nvim-treesitter').install(parsers)
vim.treesitter.language.register('systemverilog', 'verilog')
vim.treesitter.language.register('ocaml_interface', 'ocamlinterface')

vim.api.nvim_create_autocmd('FileType', {
    callback = function(ev)
        if pcall(vim.treesitter.start, ev.buf) then
            vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        end
    end,
})
