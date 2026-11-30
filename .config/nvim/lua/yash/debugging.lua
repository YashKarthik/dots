local dap, dapui = require('dap'), require('dapui')

-- ui ------------------------------------------------------------------------

dapui.setup({
    icons = { expanded = '▾', collapsed = '▸', current_frame = '▸' },
    layouts = {
        {
            position = 'left',
            size = 40,
            elements = {
                { id = 'scopes',      size = 0.4 },
                { id = 'stacks',      size = 0.25 },
                { id = 'breakpoints', size = 0.15 },
                { id = 'watches',     size = 0.2 },
            },
        },
        {
            position = 'bottom',
            size = 12,
            elements = {
                { id = 'repl',    size = 0.5 },
                { id = 'console', size = 0.5 },
            },
        },
    },
})
require('nvim-dap-virtual-text').setup()
require('telescope').load_extension('dap')

dap.listeners.after.event_initialized['dapui_config'] = function() dapui.open() end
dap.listeners.before.event_terminated['dapui_config'] = function() dapui.close() end
dap.listeners.before.event_exited['dapui_config']     = function() dapui.close() end

vim.fn.sign_define({
    { name = 'DapBreakpoint',          text = '●', texthl = 'DiagnosticError' },
    { name = 'DapBreakpointCondition', text = '◆', texthl = 'DiagnosticWarn' },
    { name = 'DapLogPoint',            text = '◇', texthl = 'DiagnosticInfo' },
    { name = 'DapStopped',             text = '▶', texthl = 'DiagnosticOk', linehl = 'Visual' },
    { name = 'DapBreakpointRejected',  text = '✗', texthl = 'DiagnosticHint' },
})

vim.keymap.set({ 'n', 'v' }, '<leader>de', function() dapui.eval() end, { desc = 'Debug: evaluate expression' })
vim.keymap.set('n', '<leader>dw', function() dapui.elements.watches.add(vim.fn.expand('<cword>')) end,
    { desc = 'Debug: watch word under cursor' })

-- python: debugpy lives in its own venv, created with
--   uv venv ~/.local/share/nvim/debugpy && uv pip install --python ~/.local/share/nvim/debugpy/bin/python debugpy
local debugpy_python = vim.fn.stdpath('data') .. '/debugpy/bin/python'
if vim.fn.executable(debugpy_python) == 1 then
    -- the debuggee runs with the project's venv python if there is one
    require('dap-python').setup(debugpy_python)
else
    vim.notify('debugpy venv not found at ' .. debugpy_python, vim.log.levels.WARN)
end

-- c, c++, rust: lldb-dap (ships with the Xcode command line tools, or `brew install llvm`) ----

local function find_lldb_dap()
    local candidates = {
        vim.fn.exepath('lldb-dap'),
        '/Library/Developer/CommandLineTools/usr/bin/lldb-dap',
        '/Applications/Xcode.app/Contents/Developer/usr/bin/lldb-dap',
        '/opt/homebrew/opt/llvm/bin/lldb-dap',
    }
    for _, path in ipairs(candidates) do
        if path ~= '' and vim.fn.executable(path) == 1 then
            return path
        end
    end
end

local lldb_dap = find_lldb_dap()
if not lldb_dap then
    vim.notify('lldb-dap not found: run `xcode-select --install` or `brew install llvm`', vim.log.levels.WARN)
    return
end

dap.adapters.lldb = {
    type = 'executable',
    command = lldb_dap,
    name = 'lldb',
}

-- rust: load rustc's lldb pretty printers so Vec/String/Option etc. show up readable
local function rust_init_commands()
    local sysroot = vim.trim(vim.fn.system({ 'rustc', '--print', 'sysroot' }))
    local etc = sysroot .. '/lib/rustlib/etc'
    if vim.v.shell_error ~= 0 or vim.fn.isdirectory(etc) == 0 then
        return {}
    end
    return {
        'command script import "' .. etc .. '/lldb_lookup.py"',
        'command source -s 0 "' .. etc .. '/lldb_commands"',
    }
end

-- build with cargo, then debug the resulting binary (asks which one if there are several)
local function cargo_target()
    return coroutine.create(function(co)
        vim.notify('cargo build...')
        local result = vim.system({ 'cargo', 'build', '--message-format=json' }, { text = true }):wait()
        if result.code ~= 0 then
            vim.notify('cargo build failed:\n' .. (result.stderr or ''), vim.log.levels.ERROR)
            coroutine.resume(co, dap.ABORT)
            return
        end
        local bins = {}
        for line in vim.gsplit(result.stdout or '', '\n', { trimempty = true }) do
            local ok, msg = pcall(vim.json.decode, line)
            if ok and msg.reason == 'compiler-artifact' and msg.executable and msg.executable ~= vim.NIL
                and vim.tbl_contains(msg.target.kind, 'bin') then
                table.insert(bins, msg.executable)
            end
        end
        if #bins == 0 then
            vim.notify('no binary targets found', vim.log.levels.ERROR)
            coroutine.resume(co, dap.ABORT)
        elseif #bins == 1 then
            coroutine.resume(co, bins[1])
        else
            vim.ui.select(bins, { prompt = 'Binary to debug:' }, function(choice)
                coroutine.resume(co, choice or dap.ABORT)
            end)
        end
    end)
end

local function prompt_executable()
    return vim.fn.input('Path to executable: ', vim.fn.getcwd() .. '/', 'file')
end

local function lldb_config(program, init_commands)
    return {
        {
            name = 'Launch',
            type = 'lldb',
            request = 'launch',
            program = program,
            cwd = '${workspaceFolder}',
            stopOnEntry = false,
            args = {},
            initCommands = init_commands,
        },
    }
end

dap.configurations.c    = lldb_config(prompt_executable)
dap.configurations.cpp  = dap.configurations.c
dap.configurations.rust = lldb_config(cargo_target, rust_init_commands())
