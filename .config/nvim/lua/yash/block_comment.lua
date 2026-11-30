-- lua/block_comment.lua  (or paste into init.lua)

-- Block-comment pairs; anything not listed falls back to 'commentstring'
local block = {
  c          = { "/* ", " */" },
  cpp        = { "/* ", " */" },
  rust       = { "/* ", " */" },
  javascript = { "/* ", " */" },
  typescript = { "/* ", " */" },
  css        = { "/* ", " */" },
  ocaml      = { "(* ", " *)" },
  haskell    = { "{- ", " -}" },
  lua        = { "--[[ ", " ]]" },
  html       = { "<!-- ", " -->" },
  markdown   = { "<!-- ", " -->" },
}

-- Treesitter language under the cursor (handles injections), else filetype
local function lang_at_cursor()
  local ok, parser = pcall(vim.treesitter.get_parser)
  if not ok or not parser then return vim.bo.filetype end
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  return parser:language_for_range({ row - 1, col, row - 1, col }):lang()
end

local function get_pair()
  local lang = lang_at_cursor()
  if block[lang] then return unpack(block[lang]) end
  local ft = vim.treesitter.language.get_filetypes(lang)[1] or vim.bo.filetype
  local cs = vim.filetype.get_option(ft, "commentstring")
  if cs == "" then cs = vim.bo.commentstring end
  local l, r = cs:match("^(.-)%%s(.-)$")
  l, r = vim.trim(l or ""), vim.trim(r or "")
  return l .. " ", (r ~= "" and " " .. r or "")
end

-- Normal mode: insert an empty block at the cursor and start typing inside it
vim.keymap.set("n", "<leader>cc", function()
  local l, r = get_pair()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  vim.api.nvim_buf_set_text(0, row - 1, col, row - 1, col, { l .. r })
  vim.api.nvim_win_set_cursor(0, { row, col + #l })
  vim.cmd("startinsert")
end, { desc = "Insert block comment" })

-- Visual mode: wrap the selection in a block comment
vim.keymap.set("x", "<leader>cc", function()
  local l, r = get_pair()
  vim.cmd("normal! \27") -- leave visual mode so '< and '> are set
  local s = vim.api.nvim_buf_get_mark(0, "<")
  local e = vim.api.nvim_buf_get_mark(0, ">")
  local eline = vim.api.nvim_buf_get_lines(0, e[1] - 1, e[1], true)[1]
  local ecol = #eline
  if e[2] < #eline then -- charwise: end just after the last (possibly multibyte) char
    ecol = e[2] + 1 + vim.str_utf_end(eline, e[2] + 1)
  end
  vim.api.nvim_buf_set_text(0, e[1] - 1, ecol, e[1] - 1, ecol, { r })
  vim.api.nvim_buf_set_text(0, s[1] - 1, s[2], s[1] - 1, s[2], { l })
end, { desc = "Wrap selection in block comment" })
