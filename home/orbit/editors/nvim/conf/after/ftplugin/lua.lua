-- Buffer-local: only Lua buffers get it (a global map would try to :source
-- whatever file is open, e.g. a .nix file, once any Lua file had been opened).
vim.keymap.set("n", "<leader>x", "<cmd>source %<cr>", { buffer = 0, desc = "Source current file" })
