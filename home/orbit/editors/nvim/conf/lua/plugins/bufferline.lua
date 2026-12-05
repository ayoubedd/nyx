return {
	"akinsho/bufferline.nvim",
	dependencies = { "nvim-tree/nvim-web-devicons" },
	-- Only shows with 2+ buffers anyway (always_show_bufferline = false).
	event = "VeryLazy",
	config = function()
		require("bufferline").setup({
			options = {
				always_show_bufferline = false,
				offsets = {
					{
						filetype = "NvimTree",
						text = "Explorer",
						separator = false,
					},
					{
						filetype = "neo-tree",
						text = "Explorer",
						separator = false,
					},
				},
				indicator = {
					style = "icon",
				},
			},
		})
	end,
}
