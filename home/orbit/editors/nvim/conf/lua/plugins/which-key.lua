return {
	"folke/which-key.nvim",
	event = "VeryLazy",
	opts = {
		icons = {
			rules = false,
			separator = "➜",
			group = "",
		},
		show_keys = true,
		show_help = false, -- show a help message in the command line for using WhichKey
		layout = {
			align = "center",
		},
		win = {
			title = true,
			padding = { 1, 1 }, -- extra window padding [top/bottom, right/left]
			no_overlap = true,
		},
		-- Group names for the leader prefixes (keymaps: plugin/keymaps/normal.lua).
		spec = {
			{ "<leader>s", group = "Search" },
			{ "<leader>l", group = "LSP" },
			{ "<leader>g", group = "Git" },
			{ "<leader>q", group = "Quit" },
		},
	},
}
