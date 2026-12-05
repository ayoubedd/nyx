return {
	-- {
	-- 	"MysticalDevil/inlay-hints.nvim",
	-- 	event = "LspAttach",
	-- 	dependencies = { "neovim/nvim-lspconfig" },
	-- 	config = function()
	-- 		require("inlay-hints").setup()
	-- 	end,
	-- },
	{

		"rachartier/tiny-inline-diagnostic.nvim",
		event = "LspAttach",
		config = function()
			-- (virtual_text = false and the rest: config/lsp.lua)
			require("tiny-inline-diagnostic").setup({
				preset = "minimal",
			})
		end,
	},
}
