-- Neovim Lua API types for emmylua_ls / lua_ls while editing this config.
return {
	"folke/lazydev.nvim",
	ft = "lua", -- only load on lua files
	opts = {
		library = {
			-- Only load luvit types when the `vim.uv` word is found
			{ path = "${3rd}/luv/library", words = { "vim%.uv" } },
		},
		-- Off with `vim.g.lazydev_enabled = false`, and in projects that bring
		-- their own .luarc.json (e.g. the Hyprland config's API stubs).
		enabled = function(root_dir)
			if vim.g.lazydev_enabled == false then
				return false
			end
			return not vim.uv.fs_stat(root_dir .. "/.luarc.json")
		end,
	},
}
