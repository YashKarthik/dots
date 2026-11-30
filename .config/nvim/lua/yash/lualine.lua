local empty = require('lualine.component'):extend()
function empty:draw(default_highlight)
    self.status = ''
    self.applied_separator = ''
    self:apply_highlights(default_highlight)
    self:apply_section_separators()
    return self.status
end

local function process_sections(sections)
    for name, section in pairs(sections) do
        local left = name:sub(9, 10) < 'x'
        for pos = 1, name ~= 'lualine_z' and #section or #section - 1 do
            table.insert(section, pos * 2, { empty })
        end
        for id, comp in ipairs(section) do
            if type(comp) ~= 'table' then
                comp = { comp }
                section[id] = comp
            end
            comp.separator = left and { right = '' } or { left = '' }
        end
    end
    return sections
end

local function mode_and_search_result()
    local searchcount = vim.fn.searchcount { maxcount = 9999 }
    if searchcount.total == 0 then
        return require('lualine.utils.mode').get_mode()
    end
    return searchcount.current .. '/' .. searchcount.total
end

local function modified()
    if vim.bo.modified then return '+'
    elseif vim.bo.modifiable == false or vim.bo.readonly == true then return '-'
    end
    return ''
end

require('lualine').setup {
    options = {
        theme = 'solarized',
        component_separators = '',
        section_separators = '',
        globalstatus = true,
    },
    sections = process_sections {
        lualine_a = { mode_and_search_result },
        lualine_b = {
            { 'filename', file_status = false, path = 1 },
            { modified },
        },
        lualine_c = { '%l:%c', '%p%%/%L' },
        lualine_x = {
            {
                'diagnostics',
                sources = { 'nvim_lsp', 'nvim_diagnostic', 'nvim_workspace_diagnostic' },
                sections = { 'error', 'warn', 'hint', 'info' },
            },
        },
        lualine_y = {
            {
                'diff',
                symbols = { added = ' ', modified = ' ', removed = ' ' },
                colored = true,
            },
            { 'branch' },
            { '%w', cond = function() return vim.wo.previewwindow end },
            { '%r', cond = function() return vim.bo.readonly end },
            { '%q', cond = function() return vim.bo.buftype == 'quickfix' end },
        },
        lualine_z = { 'fileformat', 'filetype' },
    },
    extensions = { 'quickfix' },
}
