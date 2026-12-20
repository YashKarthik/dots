-- Vim's ocaml indent file re-indents when these keywords are typed at the start of a line.
-- With the treesitter indentexpr, the half-typed top-level keyword is parsed as a continuation of
-- the previous binding, so `let` jumps to an indent. Top-level keywords don't need re-indenting.
for _, kw in ipairs({ 'let', 'open', 'type', 'val', 'external', 'exception', 'include' }) do
    vim.opt_local.indentkeys:remove('0=' .. kw)
end
