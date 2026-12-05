-- Loaded on its keys. (No mouse hover: the mouse is off, see config/options.lua.)
return {
	"lewis6991/hover.nvim",
	keys = {
		{
			"K",
			function()
				require("hover").hover()
			end,
			desc = "Hover",
		},
		{
			"gK",
			function()
				require("hover").hover_select()
			end,
			desc = "Hover (pick source)",
		},
		{
			"<C-p>",
			function()
				require("hover").hover_switch("previous")
			end,
			desc = "Hover: previous source",
		},
		{
			"<C-n>",
			function()
				require("hover").hover_switch("next")
			end,
			desc = "Hover: next source",
		},
	},
	config = function()
		require("hover").config({
			providers = {
				"hover.providers.lsp",
				"hover.providers.diagnostic",
				"hover.providers.man",
				"hover.providers.dictionary",
			},
			preview_opts = {
				border = "single",
			},
			-- Whether the contents of a currently open hover window should be moved
			-- to a :h preview-window when pressing the hover keymap.
			preview_window = false,
			title = true,
		})
	end,
}
