vim.g.mapleader = " "
vim.g.maplocalleader = "m"

local function map(mode, lhs, rhs, desc)
    vim.keymap.set(mode, lhs, rhs, { desc = desc })
end

-- editing
map("x", "<leader>p", '"_dP', "Paste over selection, keep register")
map({ "n", "v" }, "<leader>D", '"_d', "Delete without yanking")
map("v", "J", ":m '>+1<CR>gv=gv", "Move selection down")
map("v", "K", ":m '<-2<CR>gv=gv", "Move selection up")
map("n", "<Esc>", "<cmd>nohlsearch<CR>", "Clear search highlight")

-- windows
map("n", "<C-h>", "<C-w>h", "Window left")
map("n", "<C-j>", "<C-w>j", "Window down")
map("n", "<C-k>", "<C-w>k", "Window up")
map("n", "<C-l>", "<C-w>l", "Window right")

-- tabs
map("n", "<leader>tn", "<cmd>tabnew<CR>", "New tab")
map("n", "<leader>tc", "<cmd>tabclose<CR>", "Close tab")
map("n", "<leader>to", "<cmd>tabonly<CR>", "Close other tabs")
map("n", "<leader>t<", "<cmd>tabmove -1<CR>", "Move tab left")
map("n", "<leader>t>", "<cmd>tabmove +1<CR>", "Move tab right")

-- telescope
map("n", "<leader>.", "<cmd>Telescope find_files<CR>", "Find files")
map("n", "<leader>fg", "<cmd>Telescope live_grep<CR>", "Live grep")
map("n", "<leader>fw", "<cmd>Telescope grep_string<CR>", "Grep word under cursor")
map("n", "<leader>fb", "<cmd>Telescope buffers<CR>", "Buffers")
map("n", "<leader>fr", "<cmd>Telescope oldfiles<CR>", "Recent files")
map("n", "<leader>fh", "<cmd>Telescope help_tags<CR>", "Help tags")
map("n", "<leader>fs", "<cmd>Telescope lsp_document_symbols<CR>", "Document symbols")
map("n", "<leader>fS", "<cmd>Telescope lsp_dynamic_workspace_symbols<CR>", "Workspace symbols")
map("n", "<leader>fd", "<cmd>Telescope diagnostics<CR>", "Diagnostics")
map("n", "<leader>ft", "<cmd>Telescope<CR>", "Telescope pickers")
map("n", "<leader>fp", function()
    require("yash.telescope").search_dotfiles()
end, "Config files")

-- reload the current lua file
map("n", "<leader>so", "<cmd>source %<CR>", "Source current file")

-- snippets
vim.keymap.set({ "i", "s" }, "<Tab>", function()
    local ls = require("luasnip")
    if ls.expand_or_jumpable() then
        ls.expand_or_jump()
    else
        vim.api.nvim_feedkeys(vim.keycode("<Tab>"), "n", false)
    end
end, { desc = "Expand or jump snippet" })
vim.keymap.set({ "i", "s" }, "<S-Tab>", function()
    require("luasnip").jump(-1)
end, { desc = "Jump back in snippet" })

-- emacs-style motion in insert mode
map("i", "<C-a>", "<Home>", "Line start")
map("i", "<C-e>", "<End>", "Line end")
map("i", "<C-b>", "<Left>", "Char left")
map("i", "<C-f>", "<Right>", "Char right")

-- debugging
map("n", "<leader>dc", function() require("dap").continue() end, "Debug: continue")
map("n", "<leader>db", function() require("dap").toggle_breakpoint() end, "Debug: toggle breakpoint")
map("n", "<leader>dB", function()
    require("dap").set_breakpoint(vim.fn.input("Condition: "))
end, "Debug: conditional breakpoint")
map("n", "<leader>dn", function() require("dap").step_over() end, "Debug: step over")
map("n", "<leader>di", function() require("dap").step_into() end, "Debug: step into")
map("n", "<leader>do", function() require("dap").step_out() end, "Debug: step out")
map("n", "<leader>dr", function() require("dap").repl.toggle() end, "Debug: toggle REPL")
map("n", "<leader>du", function() require("dapui").toggle() end, "Debug: toggle UI")
map("n", "<leader>dt", function() require("dap").terminate() end, "Debug: terminate")

map("t", "<Esc>", "<C-\\><C-n>", "Leave terminal mode")

-- :WW saves, and formats Elixir files with `mix format`
vim.api.nvim_create_user_command("WW", function()
    vim.cmd("write")

    local filename = vim.fn.expand("%")
    if not filename:match("%.exs?$") then
        return
    end

    local bufnr = vim.api.nvim_get_current_buf()
    local view = vim.fn.winsaveview()
    vim.fn.jobstart({ "mix", "format", filename }, {
        on_exit = function(_, exit_code)
            if exit_code ~= 0 then
                return
            end
            vim.schedule(function()
                if vim.api.nvim_buf_is_valid(bufnr) then
                    vim.cmd("checktime " .. bufnr)
                    vim.fn.winrestview(view)
                end
            end)
        end,
    })
end, {})
