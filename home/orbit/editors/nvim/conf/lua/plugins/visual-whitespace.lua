return {
	"mcauley-penney/visual-whitespace.nvim",
	event = "ModeChanged", -- only does anything in visual mode
	config = true,
	opts = {
		highlight = { link = "Visual" },
		space_char = "·",
		tab_char = "→",
		nl_char = "↲",
		cr_char = "←",
		enabled = true,
		excluded = {
			filetypes = {},
			buftypes = {},
		},
	},
}
