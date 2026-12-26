-- ============================================================================
-- LSP Configuration (Neovim 0.11+ vim.lsp.config / vim.lsp.enable)
-- ============================================================================
-- Servers come from Nix (nix/home-manager/tools/neovim.nix) and are found on PATH.
-- nvim-lspconfig is only the source of per-server defaults (its lsp/*.lua);
-- its old require('lspconfig').xxx.setup() framework is deprecated.
-- Keymaps are Neovim's defaults (K, grn, gra, grr, gri, grt, gO, [d, ]d),
-- plus the Lspsaga ones in lspsaga.lua (peek, call hierarchy, outline).

return {
  {
    'neovim/nvim-lspconfig',
    event = { 'BufReadPre', 'BufNewFile' },
    dependencies = { 'saghen/blink.cmp' },
    config = function()
      vim.lsp.config('*', {
        capabilities = require('blink.cmp').get_lsp_capabilities(),
      })

      vim.lsp.config('lua_ls', {
        settings = {
          Lua = {
            diagnostics = {
              globals = { 'vim' },
            },
          },
        },
      })

      -- TOML: check and complete only what a file asks for with a
      -- `#:schema` line. By default tombi also picks schemas from SchemaStore
      -- by file name and reads them stricter than they are written, which
      -- marks valid settings in .air.toml as errors, and warns about the
      -- order of tables, as in mise.toml. A project's own tombi.toml
      -- replaces these settings.
      vim.lsp.config('tombi', {
        settings = {
          tombi = {
            schema = {
              strict = false,
              catalog = { paths = {} },
            },
            lint = {
              rules = {
                ['dotted-keys-out-of-order'] = 'off',
                ['tables-out-of-order'] = 'off',
              },
            },
          },
        },
      })

      vim.lsp.enable({ 'gopls', 'lua_ls', 'terraformls', 'tombi' })

      -- Show the message only at the end of the cursor's line: on every line,
      -- long ones (a schema's list of allowed values) would fill the screen.
      -- [d / ]d are Neovim's defaults; show the diagnostic jumped to in a
      -- float, as Lspsaga's diagnostic_jump_* did
      vim.diagnostic.config({
        virtual_text = { current_line = true },
        jump = {
          on_jump = function(diagnostic, bufnr)
            if diagnostic then
              vim.diagnostic.open_float({ bufnr = bufnr, scope = 'cursor', focus = false })
            end
          end,
        },
      })
    end,
  },
}
