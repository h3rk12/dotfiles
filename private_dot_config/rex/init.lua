rex.unbind("cmd+enter")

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
rex.bind("tmux/t", "client.tab.new")
rex.bind("tmux/x", "pane.close")
rex.bind("tmux/shift+1", "pane.move_to_new_tab")
rex.bind("tmux/g", "pane.go_to")

rex.bind("tmux/[", "pane.copy_mode.enter")
local function pane_directory(target)
  local process, err = rex.block.call("com.superlogical.terminal", "process", target)
  if not process then return nil, err end
  return (process.foreground and process.foreground.cwd) or (process.child and process.child.cwd),
    "can't tell the pane's working directory"
end

rex.action{
  name = "copy_pwd",
  title = "Copy Working Directory",
  run = function()
    local dir, err = pane_directory({})
    if not dir then error(err, 0) end
    local r, err = rex.exec({ "/usr/bin/pbcopy" }, { stdin = dir, env = { LC_CTYPE = "UTF-8" } })
    if r == nil then error(err, 0) end
    if not r.ok then error(r.stderr, 0) end
  end,
}
rex.bind("tmux/shift+y", "copy_pwd")

rex.bind("cmd+w", "client.tab.close")

local function select_session(session_id)
  rex.client.queue("session.select", { session_id = session_id })
end

rex.action{
  name = "jump_to_session_number",
  title = "Jump to Session Number",
  run = function(_, args)
    local result = rex.call("session.list", {})
    local session = result and result.sessions[args.number]
    if session then select_session(session.session_id) end
    return true
  end,
}

for number = 1, 9 do
  rex.bind("tmux/" .. number, "jump_to_session_number", { number = number })
end

local function sessions()
  local result, err = rex.call("session.list", {})
  if not result then error(err, 0) end
  return result.sessions or {}
end

rex.action{
  name = "pick_session",
  title = "Switch Session…",
  run = function(ctx)
    local items = {}
    for _, session in ipairs(sessions()) do
      items[#items + 1] = {
        id = session.session_id,
        title = session.label,
        detail = session.session_id == ctx.session_id and "Current" or nil,
        icon = "terminal",
      }
      if #items == 2000 then break end
    end
    local id = rex.ui.pick{ title = "Switch Session", placeholder = "Filter by name", items = items }
    if id and id ~= ctx.session_id then select_session(id) end
  end,
}
rex.bind("tmux/s", "pick_session")

local terminal_shell = "com.superlogical.terminal.shell"

local function project_session(dir, label, listed)
  for _, session in ipairs(listed) do
    if session.label == label then return session.session_id end
  end
  for _, session in ipairs(listed) do
    local session_id = session.session_id
    local result = rex.session.list_blocks{ session_id = session_id }
    for _, block in ipairs(result and result.blocks or {}) do
      -- list_blocks also returns detached blocks.
      if block.placement == "placed" and block.flavor == terminal_shell
        and pane_directory({ session_id = session_id, block_id = block.block_id }) == dir then
        return session_id
      end
    end
  end
end

rex.action{
  name = "launch_project",
  title = "Open Project…",
  run = function(ctx)
    local result = rex.exec({ "zoxide", "query", "--list" }, {
      env = { PATH = (os.getenv("PATH") or "") .. ":/opt/homebrew/bin:/usr/local/bin" },
    })
    local items, seen = {}, {}
    -- shortcut: zoxide lists one path per line, revisit if it supports NUL delimiters.
    for path in (result and result.ok and result.stdout or ""):gmatch("[^\n]+") do
      if path:sub(1, 1) == "/" and not seen[path] then
        seen[path] = true
        items[#items + 1] = {
          id = path, title = path:match("([^/]+)/?$") or path, subtitle = path, icon = "folder",
        }
        if #items == 2000 then break end
      end
    end
    local path = rex.ui.pick{
      title = "Open Project",
      placeholder = result and result.ok and "Filter projects or enter a directory" or "Enter a directory",
      items = items,
      allow_other = true,
    }
    if type(path) == "table" then path = path.text end
    if not path then return end
    if path == "" or path:find("%z") then error("Enter a valid directory", 0) end

    if path == "~" or path:sub(1, 2) == "~/" then
      local home = os.getenv("HOME")
      if not home then error("Home directory is unavailable", 0) end
      path = home .. path:sub(2)
    elseif path:sub(1, 1) ~= "/" then
      local base, err = pane_directory({ block_id = ctx.block_id })
      if not base then error(err, 0) end
      path = base .. "/" .. path
    end
    local resolved = rex.exec({ "/bin/pwd", "-P" }, { cwd = path })
    if not resolved or not resolved.ok then error("Directory is unavailable: " .. path, 0) end
    local dir = resolved.stdout:gsub("\n$", "")
    local label = dir
    if #label > 120 or label:find("%c") then
      local hash, err = rex.exec({ "/usr/bin/shasum", "-a", "256" }, { stdin = dir })
      if not hash or not hash.ok then error(err or hash.stderr, 0) end
      label = "Project " .. assert(hash.stdout:match("^%x+"))
    end

    local id = project_session(dir, label, sessions())
    if not id then
      -- The server coalesces simultaneous launches for the same directory.
      local created, err = rex.call("session.create", {
        label = label,
        idempotency_key = "project:" .. label,
        initial_windows = { {
          layout = rex.layout.block{ flavor = terminal_shell, options = { cwd = dir } },
        } },
      })
      if not created then error(err, 0) end
      id = created.session_id
    end
    if id ~= ctx.session_id then select_session(id) end
  end,
}
rex.bind("tmux/f", "launch_project")

rex.action{
  name = "launch_agent",
  title = "Start AI Agent…",
  run = function(ctx)
    local choice = rex.ui.pick{
      title = "Start AI Agent",
      items = {
        { id = "claude", title = "Claude Code" },
        { id = "codex", title = "Codex" },
        { id = "both", title = "Claude Code + Codex", subtitle = "Side by side" },
      },
    }
    if not choice then return end
    if not ctx.block_id then error("Focus a terminal pane first", 0) end
    local dir, err = pane_directory({ block_id = ctx.block_id })
    if not dir then error(err, 0) end

    local shell = os.getenv("SHELL") or "/bin/zsh"
    local function agent(command, label)
      return rex.layout.block{
        flavor = terminal_shell,
        label = label,
        options = { cwd = dir, command = { shell, "-ilc", command } },
      }
    end
    local claude, codex = agent("claude", "Claude Code"), agent("codex", "Codex")
    local layout = codex
    if choice == "both" then
      layout = rex.layout.horizontal(0.5, claude, codex)
    elseif choice == "claude" then
      layout = claude
    end
    local result, split_err = rex.session.new_split{
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      layout = layout,
      focus = true,
    }
    if not result then error(split_err, 0) end
  end,
}
rex.bind("tmux/a", "launch_agent")

-- Keep this exact line here: "rexdiff install" appends it to init.lua if it is missing.
require("rexdiff")

-- The Rex server is started without Homebrew in its PATH, so look for its prefix.
local brew, amber, err
for _, prefix in ipairs{ "/opt/homebrew", "/usr/local" } do
  brew = prefix
  amber, err = loadfile(brew .. "/opt/amber-rex/libexec/amber.lua")
  if amber then break end
end
if not amber then
  rex.log("warn", "amber: " .. tostring(err))
  return
end

amber().setup{
  plugins = {
    {
      "babarot/rex-workspaces",
      path = brew .. "/opt/rex-workspaces/share/rex-workspaces",
      opts = {
        bin = brew .. "/bin/rex-workspaces",
        -- Main checkouts only: a linked worktree's .git is a file.
        repos = [[zoxide query -l | while IFS= read -r d; do if [ -d "$d/.git" ]; then printf '%s\n' "$d"; fi; done]],
        layout = function(wt)
          local path = wt.path
          return rex.layout.horizontal(0.6,
            rex.layout.block{
              flavor = terminal_shell,
              label = "Agent",
              options = { cwd = path, command = { "sh", "-c", [[
agent=$(printf '%s\n' 'Claude Code' 'Codex' | fzf --prompt='Agent > ')
case "$agent" in
    'Claude Code') exec claude ;;
    Codex) exec codex ;;
    *) exec "${SHELL:-/bin/zsh}" -l ;;
esac
]] } },
            },
            rex.layout.block{ flavor = terminal_shell, label = "Shell", options = { cwd = path } })
        end,
      },
    },
  },
  actions = { { import = "actions" } },
}

rex.bind("alt+cmd+n", "workspaces_open_repo")
rex.action{
  name = "pick_worktree",
  title = "Workspaces: Pick Worktree…",
  description = "Open a worktree of the focused pane's repository, or type a name to make one",
  keywords = "git worktree switch",
  run = function(ctx)
    -- These modules are internal to rex-workspaces and may change when it updates.
    local host = require("rex-workspaces.host")
    local picker = require("rex-workspaces.picker")
    local sessions = require("rex-workspaces.sessions")
    local worktree = require("rex-workspaces.worktree")

    local repo, err = worktree.repo(host.pane_dir())
    if repo == nil then host.fail(err) end
    local session_id = sessions.find(sessions.label(repo.root)) or ctx.session_id
    local choice = picker.ask_worktree(repo, session_id)
    if choice == nil then return end

    local action, args = "workspaces_open", nil
    if choice == "" then
      action, args = "workspaces_open_repo", { repo = repo.root }
    elseif choice.path then
      args = { path = choice.path }
    else
      args = { name = choice.name, repo = repo.root }
    end
    local result, open_err = rex.invoke(action, args)
    if open_err ~= nil then error(open_err, 0) end
    return result
  end,
}
rex.bind("tmux/w", "pick_worktree")
rex.bind("tmux/shift+g", "workspaces_finish")
