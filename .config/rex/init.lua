-- Keep the Ctrl+A workflow from ~/.tmux.conf alongside Rex's native shortcuts.
local function prefix(key, action, args)
  rex.bind("ctrl+a>" .. key, action, args)
end

local terminal = "com.superlogical.terminal"

local function foreground()
  local process = rex.block.call(terminal, "process")
  return process and process.foreground
end

rex.action{
  name = "tmux_split",
  title = "Split Pane in Current Directory",
  args = { direction = "string" },
  run = function(ctx, args)
    local process = foreground()
    local _, err = rex.session.new_split{
      anchor_id = ctx.block_id,
      direction = args.direction == "right" and "horizontal" or "vertical",
      side = "after",
      focus = true,
      layout = rex.layout.block{
        flavor = terminal .. ".shell",
        options = { cwd = process and process.cwd },
      },
    }
    if err then error(err, 0) end
  end,
}

local terminal_navigators = {
  vi = true, vim = true, nvim = true, view = true, lvim = true,
  vimdiff = true, nvimdiff = true, gvim = true, fzf = true,
  tmux = true, tmate = true,
}

rex.action{
  name = "tmux_navigate",
  title = "Navigate Pane or Pass Key to Vim",
  args = { key = "string", direction = "string?", from_editor = "boolean?" },
  repeats = true,
  run = function(ctx, args)
    local process = not args.from_editor and foreground()
    if process and terminal_navigators[process.name] then
      rex.client.queue("pane.send_key", { key = args.key })
      return
    end

    if args.direction then
      local _, err = rex.session.focus_direction{ direction = args.direction, wrap = true }
      if err then error(err, 0) end
    else
      local block, describe_err = rex.session.describe_block{ block_id = ctx.block_id }
      if describe_err then error(describe_err, 0) end
      local _, err = rex.call("focus_history.reverse", {
        session_id = ctx.session_id,
        window_id = block.block.window_id,
      })
      if err then error(err, 0) end
    end
  end,
}

prefix("ctrl+a", "pane.send_key", { key = "ctrl+a" })
prefix("shift+\\", "tmux_split", { direction = "right" }) -- | on a US layout
prefix("-", "tmux_split", { direction = "down" })
prefix("ctrl+c", "client.tab.new")
prefix("c", "client.tab.new")
prefix("m", "pane.zoom")
prefix("z", "pane.zoom")
prefix("r", "client.config.reload")
prefix("[", "pane.copy_mode.enter") -- Rex already has v (select) and y (yank).
prefix("]", "pane.paste") -- Rex uses the system clipboard.
prefix("n", "client.tab.next")
prefix("p", "client.tab.previous")
prefix(",", "client.tab.rename")
prefix("s", "session.switch")
prefix("o", "pane.focus_next")
prefix("ctrl+l", "pane.send_key", { key = "ctrl+l" })

-- tmux windows start at 0; Rex tabs start at 1.
for index = 0, 9 do
  prefix(tostring(index), "client.tab.goto", { index = index + 1 })
end

for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  -- Rex measures divider movement in percent rather than terminal cells.
  prefix(key, "pane.resize", { direction = direction, amount = 5 })
  prefix("alt+" .. direction, "pane.resize", { direction = direction, amount = 5 })
  prefix("ctrl+" .. direction, "pane.resize", { direction = direction, amount = 1 })
  prefix(direction, "pane.focus", { direction = direction })
  rex.bind("ctrl+" .. key, "tmux_navigate", { key = "ctrl+" .. key, direction = direction })
end
rex.bind("ctrl+\\", "tmux_navigate", { key = "ctrl+\\" })
