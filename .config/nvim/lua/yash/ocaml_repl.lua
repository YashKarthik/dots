-- utop in a minimized floating Rex pane. It outlives nvim and is found again by
-- its label.
-- In a dune project it is `dune utop`, restarted before the next evaluation
-- whenever the built libraries have changed.
-- Code goes in with `rex send`; replies are read back with `rex capture` and
-- shown as virtual lines under the selection.
local M = {}

local OPAM = { 'opam', 'exec', '--' }
local MAX_LINES = 8
local POLL_MS = 100
local STARTUP_MS, EVAL_MS = 60000, 30000
local BOUNDS = { 0.5, 0.2, 0.5, 0.6 } -- x, y, w, h when the float is restored

local ns = vim.api.nvim_create_namespace('ocaml_repl')
local busy = false
local generation = 0 -- bumped on restart to abandon in-flight evaluations

-- Everything below runs in a coroutine so nvim never blocks on the rex CLI.
local function run(fn)
    coroutine.wrap(function()
        local ok, err = pcall(fn)
        if not ok then
            busy = false
            vim.notify('ocaml repl: ' .. tostring(err):gsub('^.-:%d+: ', ''), vim.log.levels.ERROR)
        end
    end)()
end

local function system(cmd, opts)
    local co = coroutine.running()
    vim.system(cmd, opts, vim.schedule_wrap(function(res)
        coroutine.resume(co, res)
    end))
    return coroutine.yield()
end

local function rex(args, stdin)
    local res = system(vim.list_extend({ 'rex' }, args), { text = true, stdin = stdin })
    if res.code ~= 0 then error(vim.trim(res.stderr), 0) end
    return res.stdout
end

local function sleep(ms)
    local co = coroutine.running()
    vim.defer_fn(function() coroutine.resume(co) end, ms)
    coroutine.yield()
end

local function session()
    return vim.env.REX_SESSION or error('nvim is not running inside Rex', 0)
end

local function project(buf)
    return vim.fs.root(buf, 'dune-project') or vim.fs.dirname(vim.api.nvim_buf_get_name(buf))
end

-- The label ends in a stamp of the libraries that utop was started with.
local function label(root, stamp) return 'utop:' .. root .. '#' .. (stamp or '') end

local function find(root)
    local out = vim.json.decode(rex({ 'block', 'ls', '-s', session(), '--json' }))
    local prefix = label(root)
    for _, block in ipairs(out.blocks) do
        if block.label and vim.startswith(block.label, prefix) then
            return block.block_id, block.label:sub(#prefix + 1)
        end
    end
end

-- A build directory of our own, so `dune build -w` can't lock us out.
local function build_dir(root)
    local parent = vim.fn.stdpath('cache') .. '/ocaml_repl'
    vim.fn.mkdir(parent, 'p') -- dune won't create it
    return '--build-dir=' .. parent .. '/' .. vim.fn.sha256(root):sub(1, 16)
end

local function is_dune(root) return vim.uv.fs_stat(root .. '/dune-project') ~= nil end

-- Build the libraries and hash what utop would load. nil plus dune's errors if
-- the build fails.
local function build(root)
    if not is_dune(root) then return '' end
    local res = system(vim.list_extend(vim.list_slice(OPAM), { 'dune', 'ocaml', 'top', build_dir(root), '.' }),
        { text = true, cwd = root })
    if res.code ~= 0 then return nil, vim.trim(res.stderr) end
    local hashes = {}
    for path in res.stdout:gmatch('#load "(.-)";;') do
        local file = io.open(path, 'rb')
        if file then
            hashes[#hashes + 1] = vim.fn.sha256(vim.base64.encode(file:read('*a')))
            file:close()
        end
    end
    return vim.fn.sha256(table.concat(hashes)):sub(1, 16)
end

local function api(method, args)
    args.session_id = session()
    return vim.json.decode(rex({ 'api', 'call', method, '-' }, vim.json.encode(args)))
end

-- The window nvim is in, so the float doesn't land in whichever one is active.
local function own_window()
    for _, window in ipairs(api('session.view', {}).windows) do
        for _, layer in ipairs(window.layers) do
            for _, block in ipairs(layer.blocks) do
                if block.block_id == vim.env.REX_BLOCK then return window.window_id end
            end
        end
    end
end

local function spawn(root, stamp)
    local cmd = vim.list_slice(OPAM)
    vim.list_extend(cmd, is_dune(root) and { 'dune', 'utop', build_dir(root), '.' } or { 'utop' })
    local out = api('session.new_layer', {
        window_id = own_window(),
        bounds = BOUNDS,
        focus = false,
        layout = { block = {
            flavor = 'com.superlogical.terminal.shell',
            label = label(root, stamp),
            options = { command = cmd, cwd = root },
        } },
    })
    api('session.set_layer_state', { layer_id = out.layer_id, state = 'minimized' })
    return out.block_ids[1]
end

local function capture(block)
    return vim.split(rex({ 'capture', '-s', session(), '-b', block, '--trim', '--unwrap' }), '\n')
end

local function close(block) rex({ 'block', 'close', '-s', session(), block }) end

-- The utop for this project, started or restarted if the libraries call for it.
local function ensure(root)
    local block, old = find(root)
    local stamp, err = build(root)
    if not stamp then
        if not block then error(err, 0) end
        vim.notify('ocaml repl: build failed, utop still has the old libraries\n' .. err, vim.log.levels.WARN)
    elseif not block then
        block = spawn(root, stamp)
    -- elseif stamp ~= old then
    --     local fresh = spawn(root, stamp)
    --     close(block)
    --     block = fresh
    --     vim.notify('ocaml repl: libraries changed, restarted utop (earlier definitions are gone)')
    end
    return block
end

-- utop prints "─( time )─< command N >───" above every prompt. Returns the
-- headers' line indices keyed by N, the highest N, and whether the prompt
-- under it is empty (idle, with nothing half-typed).
local function parse(lines)
    local headers, last = {}, nil
    for i, line in ipairs(lines) do
        local n = tonumber(line:match('< command (%d+) >'))
        if n then
            if n == 0 then headers = {} end -- a fresh utop in old scrollback
            headers[n], last = i, n
        end
    end
    local prompt = last and lines[headers[last] + 1]
    return headers, last, prompt ~= nil and vim.trim(prompt) == 'utop #'
end

local function wait_idle(block, timeout, after, gen)
    for _ = 1, math.ceil(timeout / POLL_MS) do
        if gen ~= generation then return end
        local lines = capture(block)
        local headers, last, idle = parse(lines)
        if idle and last > after then return lines, headers, last end
        sleep(POLL_MS)
    end
end

-- Output of commands first..last-1: what follows each echoed input (up to its
-- first line ending in ;;) until the next header. Several ;; in one selection give several commands.
local function replies(lines, headers, first, last)
    local out = {}
    for n = first, last - 1 do
        local from, to = headers[n], headers[n + 1]
        if from and to then
            local echo
            for i = from + 1, to - 1 do
                if vim.trim(lines[i]):match(';;$') then echo = i break end
            end
            for i = (echo or to) + 1, to - 1 do
                if lines[i] ~= '' then out[#out + 1] = lines[i] end
            end
        end
    end
    return out
end

-- Terminate with ;; (once). Tabs would trigger utop's completion.
function M.format(lines)
    local code = vim.trim(table.concat(lines, '\n'):gsub('\t', '  '))
    if code == '' then return end
    return code:gsub('%s*;;$', '') .. '\n;;\r'
end

local function show(buf, row, out)
    local failed = false
    for _, line in ipairs(out) do
        failed = failed or line:match('^Error') ~= nil or line:match('^Exception') ~= nil
    end
    local hl = failed and 'DiagnosticVirtualTextError' or 'Comment'
    if #out == 0 then out = { '(no output)' } end
    local virt = {}
    for i = 1, math.min(#out, MAX_LINES) do virt[#virt + 1] = { { '  » ' .. out[i], hl } } end
    if #out > MAX_LINES then
        virt[#virt + 1] = { { ('  … %d more lines in the utop float'):format(#out - MAX_LINES), hl } }
    end
    vim.api.nvim_buf_set_extmark(buf, ns, row, 0, { virt_lines = virt })
    vim.api.nvim_echo({ { vim.fn.strcharpart(out[1], 0, vim.v.echospace) } }, false, {})
end

-- Send `text` (lines), showing the reply under rows first..last.
local function eval(buf, text, first, last)
    local code = M.format(text)
    if not code then return end
    if busy then return vim.notify('ocaml repl: still evaluating', vim.log.levels.WARN) end
    busy = true
    local gen = generation
    vim.api.nvim_buf_clear_namespace(buf, ns, first, last + 1)
    -- extmark so the reply follows the code if lines move while evaluating
    local anchor = vim.api.nvim_buf_set_extmark(buf, ns, last, 0, {})

    run(function()
        local root = project(buf)
        local block = ensure(root)
        if gen ~= generation then return end
        local _, _, before = wait_idle(block, STARTUP_MS, -1, gen)
        local lines, headers, after
        if before then
            rex({ 'send', '-s', session(), '-b', block }, code)
            lines, headers, after = wait_idle(block, EVAL_MS, before, gen)
        end
        if gen ~= generation then return end
        busy = false
        if not vim.api.nvim_buf_is_valid(buf) then return end
        local pos = vim.api.nvim_buf_get_extmark_by_id(buf, ns, anchor, {})
        vim.api.nvim_buf_del_extmark(buf, ns, anchor)
        if not before then
            error('utop is busy or has unfinished input (restart it if stuck)', 0)
        elseif not lines then
            error('no reply yet, check the utop float', 0)
        end
        if pos[1] then show(buf, pos[1], replies(lines, headers, before, after)) end
    end)
end

function M.send_visual()
    local a, b = vim.fn.line('v') - 1, vim.fn.line('.') - 1
    vim.api.nvim_feedkeys(vim.keycode('<Esc>'), 'nx', false)
    local first, last = math.min(a, b), math.max(a, b)
    eval(vim.api.nvim_get_current_buf(), vim.api.nvim_buf_get_lines(0, first, last + 1, false), first, last)
end

-- The top-level phrase on the cursor's line, preferring the one under the
-- cursor when there are several.
local function phrase()
    local row, col = unpack(vim.api.nvim_win_get_cursor(0))
    row = row - 1
    local found
    for node in vim.treesitter.get_parser(0, 'ocaml'):parse()[1]:root():iter_children() do
        local r1, c1, r2, c2 = node:range()
        if node:named() and node:type() ~= 'comment' and r1 <= row and row <= r2 then
            found = found or node
            if (r1 < row or c1 <= col) and (row < r2 or col < c2) then return node end
        end
    end
    return found
end

function M.send_phrase()
    local node = phrase()
    if not node then return vim.notify('ocaml repl: no phrase under the cursor', vim.log.levels.WARN) end
    local first, _, last = node:range()
    eval(vim.api.nvim_get_current_buf(), vim.split(vim.treesitter.get_node_text(node, 0), '\n'), first, last)
end

-- Ctrl-C into utop. A pending evaluation then reports "Interrupted."
function M.interrupt()
    local buf = vim.api.nvim_get_current_buf()
    coroutine.wrap(function()
        local ok, err = pcall(function()
            local block = find(project(buf)) or error('no utop running', 0)
            rex({ 'send', '-s', session(), '-b', block }, '\3')
        end)
        if not ok then vim.notify('ocaml repl: ' .. tostring(err), vim.log.levels.ERROR) end
    end)()
end

-- Replace utop with a fresh one (or open one).
function M.restart()
    local buf = vim.api.nvim_get_current_buf()
    generation = generation + 1
    busy = true
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    run(function()
        local root = project(buf)
        local old = find(root)
        local stamp, err = build(root)
        if not stamp then error(err, 0) end
        spawn(root, stamp)
        if old then close(old) end
        busy = false
        vim.notify('ocaml repl: restarted')
    end)
end

M.namespace = ns
return M
