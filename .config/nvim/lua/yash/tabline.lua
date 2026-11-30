local M = {}

-- Derive the tab colours from the active colorscheme so it works for light and dark.
local function hl_attr(name, attr)
    return vim.api.nvim_get_hl(0, { name = name, link = false })[attr]
end

local function set_highlights()
    local normal_bg = hl_attr('Normal', 'bg')
    local normal_fg = hl_attr('Normal', 'fg')
    local bar_bg = hl_attr('CursorLine', 'bg') or hl_attr('Visual', 'bg')
    local muted = hl_attr('Comment', 'fg')
    local accent = hl_attr('Function', 'fg') or hl_attr('Special', 'fg')

    vim.api.nvim_set_hl(0, 'TabLineFill', { bg = bar_bg })
    vim.api.nvim_set_hl(0, 'TabLine', { fg = muted, bg = bar_bg })
    vim.api.nvim_set_hl(0, 'TabLineSel', { fg = normal_fg, bg = normal_bg, bold = true })
    vim.api.nvim_set_hl(0, 'TabLineAccent', { fg = accent, bg = normal_bg, bold = true })
    vim.api.nvim_set_hl(0, 'TabLineMod', { fg = accent, bg = bar_bg })
end

function M.render()
    local current = vim.fn.tabpagenr()
    local out = {}
    for i = 1, vim.fn.tabpagenr('$') do
        local buf = vim.fn.tabpagebuflist(i)[vim.fn.tabpagewinnr(i)]
        local name = vim.fn.fnamemodify(vim.fn.bufname(buf), ':t')
        if name == '' then name = '[No Name]' end
        local modified = vim.fn.getbufvar(buf, '&modified') == 1
        local selected = i == current

        table.insert(out, '%' .. i .. 'T')
        table.insert(out, selected and '%#TabLineAccent#▎%#TabLineSel#' or '%#TabLine# ')
        table.insert(out, ' ' .. i .. ' ' .. name .. ' ')
        if modified then
            table.insert(out, (selected and '%#TabLineAccent#' or '%#TabLineMod#') .. '● ')
        end
        table.insert(out, '%#TabLineFill#│')
    end
    table.insert(out, '%T%#TabLineFill#')
    return table.concat(out)
end

function M.setup()
    set_highlights()
    vim.api.nvim_create_autocmd('ColorScheme', { callback = set_highlights })
    vim.o.tabline = "%!v:lua.require'yash.tabline'.render()"
end

return M
