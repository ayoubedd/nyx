return {
	"goolord/alpha-nvim",
	-- Dashboard only when nvim starts without files.
	event = "VimEnter",
	cond = function()
		return vim.fn.argc() == 0
	end,
	dependencies = {
		"nvim-tree/nvim-web-devicons",
	},

	config = function()
		local alpha = require("alpha")
		alpha.setup(require("alpha.themes.theta").config)
	end,
}
