return {
  "nvim-lua/plenary.nvim", -- lua functions that many plugins use

  {
    "christoomey/vim-tmux-navigator",
    init = function()
      local block = vim.env.REX_BLOCK
      if not block or block == "" or (vim.env.TMUX and vim.env.TMUX ~= "") then
        return
      end

      vim.g.tmux_navigator_no_mappings = 1
      for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right", ["\\"] = "" }) do
        vim.keymap.set("n", "<C-" .. key .. ">", function()
          local previous = vim.api.nvim_get_current_win()
          vim.cmd.wincmd(direction == "" and "p" or key)
          if previous == vim.api.nvim_get_current_win() then
            local cmd = {
              "rex", "--autostart=false", "do", "-s", block, "-b", block,
              "tmux_navigate", "key=ctrl+" .. key, "from_editor=true",
            }
            if direction ~= "" then
              table.insert(cmd, "direction=" .. direction)
            end
            vim.system(cmd, { text = true, timeout = 2000 }, function(result)
              if result.code ~= 0 then
                vim.schedule(function()
                  vim.notify(vim.trim(result.stderr or ""), vim.log.levels.WARN)
                end)
              end
            end)
          end
        end, { desc = "Navigate Neovim splits and Rex panes" })
      end
    end,
  },

  "inkarkat/vim-ReplaceWithRegister", -- replace with register contents using motion (gr + motion)
}
