-- The folder the pane in ctx is in. An interactive shell reports pwd as a
-- file://host/path URL; a pane running a script (such as the worktree
-- overview) doesn't, so fall back to its foreground process's directory.
local function block_dir(ctx)
  local res, err = rex.block.call("com.superlogical.terminal", "pwd", { block_id = ctx.block_id })
  if err ~= nil then error(err, 0) end
  if res.pwd ~= nil then
    local path = res.pwd:gsub("^file://[^/]*", ""):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
    return path
  end
  local proc, perr = rex.block.call("com.superlogical.terminal", "process", { block_id = ctx.block_id })
  if perr ~= nil then error(perr, 0) end
  local dir = proc.foreground and proc.foreground.cwd
  if dir == nil then error("can't tell which folder this pane is in", 0) end
  return dir
end

rex.action{
  name     = "linear_open",
  title    = "Open Linear Issue",
  keywords = "linear ticket issue",
  run      = function(ctx)
    local dir = block_dir(ctx)
    local r = rex.exec({ os.getenv("HOME") .. "/.config/rex/linear-open.sh", dir }, { timeout = 15 })
    if not r.ok then error(r.stderr ~= "" and r.stderr:gsub("%s+$", "") or "linear-open failed", 0) end
  end,
}

rex.action{
  name     = "github_pr_open",
  title    = "Open GitHub Pull Request",
  keywords = "github pr pull request",
  run      = function(ctx)
    local dir = block_dir(ctx)
    -- gh is installed with mise, which the Rex server's PATH doesn't include.
    local gh = os.getenv("HOME") .. "/.local/share/mise/shims/gh"
    local r = rex.exec({ gh, "pr", "view", "--web" }, { cwd = dir, timeout = 15 })
    if not r.ok then error(r.stderr ~= "" and r.stderr:gsub("%s+$", "") or "gh pr view failed", 0) end
  end,
}

rex.action{
  name     = "worktrees_open",
  title    = "Toggle Worktree Overview",
  keywords = "worktrunk worktrees wt list ci pr dashboard",
  run      = function(ctx)
    -- Toggle: a second press closes the popover the first one opened.
    local view, verr = rex.call("session.view", { session_id = ctx.session_id })
    if verr ~= nil then error(verr, 0) end
    local window_id, popover
    for _, win in ipairs(view.windows) do
      for _, layer in ipairs(win.layers) do
        for _, b in ipairs(layer.blocks or {}) do
          if b.block_id == ctx.block_id then window_id = win.window_id end
        end
      end
      if window_id == win.window_id then
        for _, layer in ipairs(win.layers) do
          for _, b in ipairs(layer.blocks or {}) do
            if layer.kind ~= "tiled" and b.label == "worktrees" then popover = layer.layer_id end
          end
        end
        break
      end
    end
    if popover ~= nil then
      local _, cerr = rex.call("session.close_layer", { session_id = ctx.session_id, layer_id = popover })
      if cerr ~= nil then error(cerr, 0) end
      return
    end

    local dir = block_dir(ctx)
    local _, werr = rex.call("session.new_layer", {
      session_id = ctx.session_id,
      window_id  = window_id,
      bounds     = { 0.05, 0.08, 0.9, 0.84 },
      focus      = true,
      layout     = { block = {
        flavor  = "com.superlogical.terminal.shell",
        label   = "worktrees",
        -- Runs through the login shell, so wt and gh are on its PATH.
        options = { cwd = dir, command = { os.getenv("HOME") .. "/.config/rex/worktrees.sh", dir } },
      } },
    })
    if werr ~= nil then error(werr, 0) end
  end,
}

-- One session per worktree, labelled with the worktree's folder name: the
-- branch in a worktree can change, but its folder doesn't. A renamed session
-- no longer matches, so the next switch opens a fresh one.
local function worktree_session_find(path)
  local label = path:gsub("/+$", ""):match("([^/]+)$")
  local list, err = rex.call("session.list")
  if err ~= nil then error(err, 0) end
  for _, s in ipairs(list.sessions or {}) do
    if s.label == label then return s.session_id, label end
  end
  return nil, label
end

rex.action{
  name     = "worktree_session",
  title    = "Open Worktree Session",
  keywords = "worktrunk worktree session claude",
  args     = { path = "string" },
  run      = function(ctx, args)
    local id, label = worktree_session_find(args.path)
    local created = id == nil
    if created then
      local s, err = rex.call("session.create", {
        label           = label,
        initial_windows = { { layout = { block = {
          flavor  = "com.superlogical.terminal.shell",
          options = { cwd = args.path, command = { "claude" } },
        } } } },
      })
      if err ~= nil then error(err, 0) end
      id = s.session_id
    end
    rex.client.queue("session.select", { session_id = id })
    return { session_id = id, created = created }
  end,
}

rex.action{
  name  = "worktree_session_close",
  title = "Close Worktree Session",
  args  = { path = "string" },
  run   = function(ctx, args)
    local id = worktree_session_find(args.path)
    if id == nil then return { closed = false } end
    -- The server only destroys a session this connection is attached to.
    local _, aerr = rex.call("session.attach", { session_id = id })
    if aerr ~= nil then error(aerr, 0) end
    local _, err = rex.call("session.destroy", { session_id = id })
    if err ~= nil then error(err, 0) end
    return { closed = true }
  end,
}

rex.action{
  name     = "branch_checkout",
  title    = "Check Out Recent Branch",
  keywords = "git branch checkout switch fbr",
  run      = function(ctx)
    local dir = block_dir(ctx)
    local r = rex.exec({ "/usr/bin/git", "for-each-ref", "--sort=-committerdate", "refs/heads/",
      "--format=%(refname:short)|%(committerdate:relative)|%(HEAD)" }, { cwd = dir, timeout = 15 })
    if not r.ok then error(r.stderr ~= "" and r.stderr:gsub("%s+$", "") or "git for-each-ref failed", 0) end

    local items = {}
    for line in r.stdout:gmatch("[^\n]+") do
      local name, when, head = line:match("^(.-)|(.-)|(.*)$")
      if #items < 2000 then
        items[#items + 1] = { id = name, icon = "branch", detail = when,
          subtitle = head == "*" and "current branch" or nil }
      end
    end

    local branch, reason = rex.ui.pick{ title = "Check out branch", placeholder = "Filter branches", items = items }
    if branch == nil then
      if reason == "cancelled" then return end
      error("branch picker: " .. tostring(reason), 0)
    end

    local co = rex.exec({ "/usr/bin/git", "checkout", branch }, { cwd = dir, timeout = 30 })
    if not co.ok then error((co.stderr:gsub("%s+$", "")), 0) end
  end,
}

-- Cmd+Shift+L never reaches Rex on this Mac; another app takes it.
rex.bind("alt+cmd+l", "linear_open")
rex.bind("alt+cmd+g", "github_pr_open")
rex.bind("alt+cmd+w", "worktrees_open")
rex.bind("alt+cmd+b", "branch_checkout")
