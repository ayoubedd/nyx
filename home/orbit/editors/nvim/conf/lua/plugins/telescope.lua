return {
	"nvim-telescope/telescope.nvim",
	tag = "v0.2.2",
	-- Loaded by its command (all keymaps go through :Telescope) or a require().
	cmd = "Telescope",
	dependencies = {
		"nvim-lua/plenary.nvim",
		-- Native fzf sorter (C): much faster find_files/grep sorting than the
		-- Lua one. Built with make/gcc from programs.neovim.extraPackages.
		{ "nvim-telescope/telescope-fzf-native.nvim", build = "make" },
	},
	config = function()
		local telescope = require("telescope")
		telescope.setup({})
		pcall(telescope.load_extension, "fzf")
	end,
}
