-- vim.keymap.set: non-recursive by default and takes Lua functions.
-- Group names for which-key (<leader>s / l / g) are in plugins/which-key.lua.
local map = vim.keymap.set

map("n", "<S-l>", "<cmd>BufferLineCycleNext<cr>", { desc = "Next buffer" })
map("n", "<S-h>", "<cmd>BufferLineCyclePrev<cr>", { desc = "Previous buffer" })

map("n", "<C-l>", "<C-w>l", { desc = "Go to right split" })
map("n", "<C-h>", "<C-w>h", { desc = "Go to left split" })
map("n", "<C-j>", "<C-w>j", { desc = "Go to lower split" })
map("n", "<C-k>", "<C-w>k", { desc = "Go to upper split" })

map("n", "<Esc>", "<cmd>nohlsearch<cr>", { desc = "Clear search highlight" })

map("n", "<left>", '<cmd>echo "Use h to move!!"<cr>')
map("n", "<right>", '<cmd>echo "Use l to move!!"<cr>')
map("n", "<up>", '<cmd>echo "Use k to move!!"<cr>')
map("n", "<down>", '<cmd>echo "Use j to move!!"<cr>')

map("n", "<leader>qq", "<cmd>qa!<cr>", { desc = "Force quit" })
map("n", "<leader>c", "<cmd>bd<cr>", { desc = "Close buffer" })

-- <CR> clears the search highlight when one is shown; otherwise it passes
-- through (quickfix jumps, cursor down). An expr map returns the keys to run.
map("n", "<cr>", function()
	if vim.v.hlsearch == 1 then
		vim.cmd.nohlsearch()
		return ""
	end
	return "<CR>"
end, { expr = true, desc = "Clear search highlight" })

-- Split sizes
map("n", "<M-l>", "<c-w>5<", { desc = "Decrease width of split" })
map("n", "<M-h>", "<c-w>5>", { desc = "Increase width of split" })
map("n", "<M-k>", "<C-W>+", { desc = "Increase height of split" })
map("n", "<M-j>", "<C-W>-", { desc = "Decrease height of split" })
map("n", "<M-=>", "<C-W>=", { desc = "Equalize split sizes" })

-- Search
map("n", "<leader>sf", "<cmd>Telescope find_files<cr>", { desc = "Find files" })
map("n", "<leader>sb", "<cmd>Telescope buffers<cr>", { desc = "Find buffers" })
map("n", "<leader>sg", "<cmd>Telescope live_grep<cr>", { desc = "Live grep" })
map("n", "<leader>sr", "<cmd>Telescope registers<cr>", { desc = "Search registers" })

-- LSP
map("n", "<leader>li", "<cmd>checkhealth vim.lsp<cr>", { desc = "Language server info" })
map("n", "<leader>lK", vim.lsp.buf.signature_help, { desc = "Signature help" })
map("n", "<leader>lD", "<cmd>Telescope diagnostics<cr>", { desc = "Diagnostics (Telescope)" })
map("n", "<leader>ls", "<cmd>Telescope lsp_document_symbols<cr>", { desc = "Document symbols" })
map("n", "<leader>lS", "<cmd>Telescope lsp_workspace_symbols<cr>", { desc = "Workspace symbols" })
map("n", "<leader>lt", "<cmd>Telescope lsp_type_definitions<cr>", { desc = "Type definition" })
map("n", "<leader>ld", "<cmd>Telescope lsp_definitions<cr>", { desc = "Go to definition" })
map("n", "<leader>lR", "<cmd>Telescope lsp_references<cr>", { desc = "References" })
map("n", "gd", vim.lsp.buf.definition, { desc = "Go to definition" })
map("n", "<leader>lr", vim.lsp.buf.rename, { desc = "Rename" })
map({ "n", "x" }, "<leader>la", vim.lsp.buf.code_action, { desc = "Code action" })
map("n", "<leader>lh", function()
	vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = 0 }), { bufnr = 0 })
end, { desc = "Toggle inlay hints" })

-- Diagnostics (built in; floats are rounded with the source, see config/lsp.lua)
map("n", "<leader>le", vim.diagnostic.open_float, { desc = "Line diagnostics" })
map("n", "<leader>ln", function()
	vim.diagnostic.jump({ count = 1, float = true })
end, { desc = "Next diagnostic" })
map("n", "<leader>lp", function()
	vim.diagnostic.jump({ count = -1, float = true })
end, { desc = "Previous diagnostic" })

-- Git
map("n", "<leader>gc", "<cmd>Telescope git_commits<cr>", { desc = "Git commits" })
map("n", "<leader>gb", "<cmd>Telescope git_branches<cr>", { desc = "Git branches" })
map("n", "<leader>gs", "<cmd>Telescope git_status<cr>", { desc = "Git status" })
