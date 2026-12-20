-- Render $$...$$ (and ```math / ```latex) blocks in markdown buffers as images,
-- using the kitty graphics protocol with unicode placeholders (Ghostty, kitty, Rex).
-- Math is typeset by MathJax (mathjax-render/render.js) -> SVG -> PNG.
local M = {}

local dia = require('yash.latex_render_diacritics')
local ns = vim.api.nvim_create_namespace('latex_render')
local root = vim.fn.stdpath('config') .. '/mathjax-render'
local cache_dir = vim.fn.stdpath('cache') .. '/latex_render'
local PLACEHOLDER = vim.fn.nr2char(0x10EEEE)

local cfg = {
  cell = { w = 10, h = 20 },     -- terminal cell size in px (used to size images)
  scale = 1.6,                  -- multiplier on font size
  max_cols = 100,                -- cap on image width in cells
  conceal = true,                -- hide the source while the cursor is outside the block
  filetypes = { 'markdown' },
}

local job, pending, next_req = nil, {}, 0
local images = {}   -- cache key -> { id, w, h, cols, rows }
local next_id = 0x100
local enabled = {}  -- bufnr -> true
local timers = {}

-- terminal output -------------------------------------------------------------

local function send(s)
  if vim.api.nvim_ui_send then
    vim.api.nvim_ui_send(s)
  else
    io.stdout:write(s)
    io.stdout:flush()
  end
end

local function b64(s) return vim.base64.encode(s) end

local function transmit(img, path)
  -- a=T transmit+display, U=1 unicode placeholder, t=f file path, q=2 no replies
  send(('\27_Ga=T,f=100,t=f,U=1,i=%d,c=%d,r=%d,q=2;%s\27\\'):format(img.id, img.cols, img.rows, b64(path)))
end

local function hl_for(id)
  local name = 'LatexImg' .. id
  vim.api.nvim_set_hl(0, name, { fg = id, ctermfg = 0 })
  return name
end

local function placeholder_lines(img)
  local hl = hl_for(img.id)
  local lines = {}
  for r = 1, img.rows do
    local parts = {}
    for c = 1, img.cols do
      parts[#parts + 1] = PLACEHOLDER .. vim.fn.nr2char(dia[r]) .. vim.fn.nr2char(dia[c])
    end
    lines[r] = { { table.concat(parts), hl } }
  end
  return lines
end

-- renderer process ------------------------------------------------------------

local function ensure_job()
  if job and job > 0 then return true end
  if vim.fn.isdirectory(root .. '/node_modules') == 0 then
    vim.notify('latex_render: run `npm install` in ' .. root, vim.log.levels.ERROR)
    return false
  end
  vim.fn.mkdir(cache_dir, 'p')
  local buf = ''
  job = vim.fn.jobstart({ 'node', root .. '/render.js' }, {
    stdout_buffered = false,
    on_stdout = function(_, data)
      data[1] = buf .. data[1]
      buf = data[#data]
      for i = 1, #data - 1 do
        local ok, msg = pcall(vim.json.decode, data[i])
        if ok and msg and pending[msg.id] then
          local cb = pending[msg.id]
          pending[msg.id] = nil
          cb(msg)
        end
      end
    end,
    on_exit = function() job = nil; pending = {} end,
  })
  return job > 0
end

local function fg_hex()
  local hl = vim.api.nvim_get_hl(0, { name = 'Normal', link = false })
  return string.format('#%06x', hl.fg or 0xffffff)
end

--- Get (or render) the image for a tex string; calls cb(img|nil, err).
local function get_image(tex, cb)
  local color = fg_hex()
  local px = math.floor(cfg.cell.h * 0.8 * cfg.scale * 2) -- 2x supersampled
  local key = vim.fn.sha256(tex .. color .. px)
  local img = images[key]
  if img then return cb(img) end
  if not ensure_job() then return cb(nil, 'renderer unavailable') end
  next_req = next_req + 1
  local out = ('%s/%s.png'):format(cache_dir, key)
  pending[next_req] = function(msg)
    if not msg.ok then return cb(nil, msg.err) end
    -- image is supersampled 2x; display size in cells
    local cols = math.max(1, math.min(cfg.max_cols, math.ceil(msg.w / 2 / cfg.cell.w)))
    local rows = math.max(1, math.min(#dia, math.ceil(msg.h / 2 / cfg.cell.h)))
    next_id = next_id + 1
    img = { id = next_id, cols = cols, rows = rows }
    images[key] = img
    transmit(img, out)
    cb(img)
  end
  vim.fn.chansend(job, vim.json.encode({ id = next_req, tex = tex, out = out, color = color, px = px }) .. '\n')
end

-- block detection -------------------------------------------------------------

local function find_blocks(lines)
  local blocks, i, n = {}, 1, #lines
  while i <= n do
    local l = lines[i]
    local fence, lang = l:match('^%s*(```+)%s*([%w_]*)')
    if not fence then fence, lang = l:match('^%s*(~~~+)%s*([%w_]*)') end
    if fence then
      local j = i + 1
      while j <= n and not lines[j]:match('^%s*' .. fence:sub(1, 1) .. '%' .. fence:sub(1, 1) .. '%' .. fence:sub(1, 1)) do j = j + 1 end
      if lang == 'math' or lang == 'latex' or lang == 'tex' then
        blocks[#blocks + 1] = { s = i, e = math.min(j, n), tex = table.concat(lines, '\n', i + 1, math.max(i, j - 1)) }
      end
      i = j + 1
    else
      local one = l:match('^%s*%$%$(.+)%$%$%s*$')
      if one then
        blocks[#blocks + 1] = { s = i, e = i, tex = one }
        i = i + 1
      elseif l:match('^%s*%$%$') then
        local first = l:match('^%s*%$%$(.*)$')
        local j, body = i, { first }
        local closed = false
        while j < n do
          j = j + 1
          local tail = lines[j]:match('^(.-)%$%$%s*$')
          if tail then body[#body + 1] = tail; closed = true; break end
          body[#body + 1] = lines[j]
        end
        if closed then
          blocks[#blocks + 1] = { s = i, e = j, tex = table.concat(body, '\n') }
          i = j + 1
        else
          i = i + 1
        end
      else
        i = i + 1
      end
    end
  end
  return blocks
end

-- drawing ---------------------------------------------------------------------

local rendered = {} -- bufnr -> list of { s, e, img|nil, err }

local function draw(buf)
  if not vim.api.nvim_buf_is_valid(buf) then return end
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local list = rendered[buf] or {}
  local nlines = vim.api.nvim_buf_line_count(buf)
  local cur
  if vim.api.nvim_get_current_buf() == buf then cur = vim.api.nvim_win_get_cursor(0)[1] end
  for _, b in ipairs(list) do
    local s, e = b.s - 1, b.e - 1 -- 0-based
    local editing = cur and cur >= b.s and cur <= b.e
    if b.err then
      vim.api.nvim_buf_set_extmark(buf, ns, e, 0, {
        virt_lines = { { { '  ' .. b.err:sub(1, 120), 'DiagnosticError' } } },
      })
    elseif b.img then
      local vl = placeholder_lines(b.img)
      local can_hide = cfg.conceal and not editing and e + 1 < nlines
      if can_hide then
        for r = s, e do
          local len = #(vim.api.nvim_buf_get_lines(buf, r, r + 1, false)[1] or '')
          vim.api.nvim_buf_set_extmark(buf, ns, r, 0, { end_row = r, end_col = len, conceal_lines = '' })
        end
        vim.api.nvim_buf_set_extmark(buf, ns, e + 1, 0, { virt_lines = vl, virt_lines_above = true })
      else
        vim.api.nvim_buf_set_extmark(buf, ns, e, 0, { virt_lines = vl })
      end
    end
  end
end

function M.refresh(buf)
  buf = buf == 0 and vim.api.nvim_get_current_buf() or buf
  if not enabled[buf] or not vim.api.nvim_buf_is_valid(buf) then return end
  local blocks = find_blocks(vim.api.nvim_buf_get_lines(buf, 0, -1, false))
  local list = {}
  rendered[buf] = list
  local left = #blocks
  if left == 0 then return draw(buf) end
  for idx, b in ipairs(blocks) do
    list[idx] = { s = b.s, e = b.e }
    get_image(b.tex, function(img, err)
      if rendered[buf] ~= list then return end -- superseded
      list[idx].img, list[idx].err = img, err
      left = left - 1
      if left == 0 then vim.schedule(function() draw(buf) end) end
    end)
  end
end

local function debounce(buf)
  if timers[buf] then timers[buf]:stop() else timers[buf] = vim.uv.new_timer() end
  timers[buf]:start(150, 0, vim.schedule_wrap(function() M.refresh(buf) end))
end

function M.enable(buf)
  buf = (buf == nil or buf == 0) and vim.api.nvim_get_current_buf() or buf
  if enabled[buf] then return end
  enabled[buf] = true
  if cfg.conceal then
    for _, win in ipairs(vim.fn.win_findbuf(buf)) do
      if vim.wo[win].conceallevel < 1 then vim.wo[win].conceallevel = 2 end
    end
  end
  local g = vim.api.nvim_create_augroup('latex_render_' .. buf, { clear = true })
  vim.api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI', 'BufWinEnter' }, {
    group = g, buffer = buf, callback = function() debounce(buf) end,
  })
  vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
    group = g, buffer = buf, callback = function() draw(buf) end,
  })
  vim.api.nvim_create_autocmd({ 'ColorScheme', 'VimResume' }, {
    group = g, callback = function()
      images = {} -- terminal may have dropped images; re-transmit
      M.refresh(buf)
    end,
  })
  vim.api.nvim_create_autocmd('BufDelete', {
    group = g, buffer = buf, callback = function() enabled[buf] = nil; rendered[buf] = nil end,
  })
  M.refresh(buf)
end

function M.disable(buf)
  buf = (buf == nil or buf == 0) and vim.api.nvim_get_current_buf() or buf
  enabled[buf] = nil
  rendered[buf] = nil
  pcall(vim.api.nvim_del_augroup_by_name, 'latex_render_' .. buf)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
end

function M.toggle(buf)
  buf = (buf == nil or buf == 0) and vim.api.nvim_get_current_buf() or buf
  if enabled[buf] then M.disable(buf) else M.enable(buf) end
end

function M.setup(opts)
  cfg = vim.tbl_deep_extend('force', cfg, opts or {})
  vim.api.nvim_create_user_command('LatexRender', function(a)
    local f = ({ on = M.enable, off = M.disable })[a.args] or M.toggle
    f(0)
  end, { nargs = '?', complete = function() return { 'on', 'off' } end })
  vim.api.nvim_create_autocmd('FileType', {
    pattern = cfg.filetypes,
    callback = function(a) M.enable(a.buf) end,
  })
  -- the current buffer may already have its filetype set
  if vim.tbl_contains(cfg.filetypes, vim.bo.filetype) then M.enable(0) end
end

return M
