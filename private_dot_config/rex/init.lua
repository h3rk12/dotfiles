rex.mode("tmux", { exclusive = true })
rex.bind("ctrl+t", "client.mode.enter", { name = "tmux", once = true })

rex.bind("tmux/ctrl+t", "pane.send_key", { key = "ctrl+t" })
rex.action{
  name = "close_pane_or_tab",
  title = "Close Pane or Tab",
  run = function()
    local view = rex.session.view{}
    if not view then
      return
    end
    for _, window in ipairs(view.windows) do
      if window.window_id == view.active_window_id then
        local panes = 0
        for _, layer in ipairs(window.layers) do
          panes = panes + #layer.blocks
        end
        if panes > 1 then
          rex.client.queue("pane.close")
        else
          rex.client.queue("client.tab.close")
        end
        return
      end
    end
  end,
}
rex.bind("tmux/d", "close_pane_or_tab")
rex.bind("tmux/shift+'", "pane.split", { direction = "down" })
rex.bind("tmux/shift+5", "pane.split", { direction = "right" })
rex.bind("tmux/shift+\\", "pane.balance")
rex.bind("tmux/=", "pane.balance")
rex.bind("tmux/t", "client.tab.new")
rex.bind("tmux/shift+9", "session.previous")
rex.bind("tmux/shift+0", "session.next")
rex.bind("tmux/,", "client.tab.rename")
rex.bind("tmux/p", "client.tab.previous")
rex.bind("tmux/ctrl+p", "client.tab.previous")
rex.bind("tmux/n", "client.tab.next")
rex.bind("tmux/ctrl+n", "client.tab.next")

rex.bind("tmux/left", "pane.focus.left")
rex.bind("tmux/down", "pane.focus.down")
rex.bind("tmux/up", "pane.focus.up")
rex.bind("tmux/right", "pane.focus.right")
rex.bind("tmux/h", "pane.focus.left")
rex.bind("tmux/ctrl+h", "pane.focus.left")
rex.bind("tmux/j", "pane.focus.down")
rex.bind("tmux/ctrl+j", "pane.focus.down")
rex.bind("tmux/k", "pane.focus.up")
rex.bind("tmux/ctrl+k", "pane.focus.up")
rex.bind("tmux/l", "pane.focus.right")
rex.bind("tmux/ctrl+l", "pane.focus.right")
rex.bind("tmux/o", "pane.focus_next")
rex.bind("tmux/ctrl+o", "pane.focus_next")
rex.bind("tmux/;", "client.navigate.back")
rex.bind("tmux/z", "pane.zoom")
rex.bind("tmux/c", "client.tab.new")
rex.bind("tmux/x", "pane.close")

rex.bind("tmux/[", "pane.copy_mode.enter")
rex.bind("tmux/shift+y", "pane.send_key", { key = "f12" })

local pending_close
rex.action{
  name = "close_with_last_tab_confirmation",
  title = "Close (Press Twice for the Last Tab)",
  run = function(ctx)
    local sessions = rex.call("session.list", {})
    local view = rex.session.view{}
    if not sessions or not view then
      pending_close = nil
      return true
    end

    if #sessions.sessions > 1 or #view.windows > 1 then
      pending_close = nil
      rex.client.queue("client.close")
      return true
    end

    if #sessions.sessions == 1 and #view.windows == 1 and ctx.client_id then
      local now = os.time()
      local target = ctx.client_id .. ":" .. view.windows[1].window_id .. ":" .. (ctx.block_id or "")
      -- shortcut: os.time has second precision; use a monotonic clock when Rex exposes one.
      if pending_close and pending_close.target == target and now >= pending_close.time
          and now - pending_close.time <= 1 then
        pending_close = nil
        rex.client.queue("client.close")
      else
        pending_close = { target = target, time = now }
      end
    else
      pending_close = nil
    end
    return true
  end,
}
rex.bind("cmd+w", "close_with_last_tab_confirmation")

rex.action{
  name = "jump_to_session_number",
  title = "Jump to Session Number",
  run = function(_, args)
    local result = rex.call("session.list", {})
    local session = result and result.sessions[args.number]
    if session then
      rex.client.queue("session.select", { session_id = session.session_id })
    end
    return true
  end,
}

for number = 1, 9 do
  rex.bind("tmux/" .. number, "jump_to_session_number", { number = number })
end
