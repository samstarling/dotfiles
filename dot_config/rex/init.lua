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

-- One session per worktree, found by where its first pane's program runs
-- rather than by label, so renaming a session doesn't lose it and an
-- unrelated session with the same name never matches. The program keeps
-- reporting its folder after the worktree is deleted.
local function first_block(view)
  for _, win in ipairs(view.windows or {}) do
    for _, layer in ipairs(win.layers) do
      if layer.kind == "tiled" and layer.blocks and layer.blocks[1] then return layer.blocks[1].block_id end
    end
  end
end

-- Pane folders come back with symlinks resolved. A removed worktree can't be
-- resolved, so it keeps the spelling it was given.
local function resolved(path)
  local r = rex.exec({ "/bin/realpath", path }, { timeout = 5 })
  if r ~= nil and r.ok then return (r.stdout:gsub("%s+$", "")) end
  return (path:gsub("/+$", ""))
end

-- Each session's ID and its first pane's folder.
local function session_folders(ctx)
  local list, err = rex.call("session.list")
  if err ~= nil then error(err, 0) end
  local out = {}
  for _, s in ipairs(list.sessions or {}) do
    local id = s.session_id
    -- Reading another session's panes needs this connection attached to it.
    local _, aerr = rex.call("session.attach", { session_id = id })
    if aerr == nil then
      local view = rex.call("session.view", { session_id = id })
      local block = view and first_block(view)
      local proc = block and rex.call("block.method", { session_id = id, block_id = block, method = "process" })
      local cwd = proc and proc.foreground and proc.foreground.cwd
      if id ~= ctx.session_id then rex.call("session.detach", { session_id = id }) end
      if cwd ~= nil then out[#out + 1] = { id = id, cwd = cwd } end
    end
  end
  return out
end

local function inside(dir, root)
  return dir == root or dir:sub(1, #root + 1) == root .. "/"
end

-- Matching sessions, oldest first: session IDs are ordered by creation time.
local function worktree_sessions(ctx, path)
  local root = resolved(path)
  local found = {}
  for _, s in ipairs(session_folders(ctx)) do
    if inside(s.cwd, root) then found[#found + 1] = s.id end
  end
  table.sort(found)
  return found
end

local function session_destroy(ctx, id)
  local _, aerr = rex.call("session.attach", { session_id = id })
  if aerr ~= nil then return aerr end
  local _, err = rex.call("session.destroy", { session_id = id })
  if err ~= nil and id ~= ctx.session_id then rex.call("session.detach", { session_id = id }) end
  return err
end

rex.action{
  name     = "worktree_session",
  title    = "Open Worktree Session",
  keywords = "worktrunk worktree session claude",
  args     = { path = "string" },
  run      = function(ctx, args)
    local id = worktree_sessions(ctx, args.path)[1]
    local created = id == nil
    if created then
      local s, err = rex.call("session.create", {
        label           = resolved(args.path):match("([^/]+)$"),
        initial_windows = { { layout = { block = {
          flavor  = "com.superlogical.terminal.shell",
          options = { cwd = args.path, command = { "claude" } },
        } } } },
      })
      if err ~= nil then error(err, 0) end
      id = s.session_id
      -- Two switches at once can both find nothing and both create. Each then
      -- sees the other, and the newer one closes itself.
      local oldest = worktree_sessions(ctx, args.path)[1]
      if oldest ~= nil and oldest < id then
        local derr = session_destroy(ctx, id)
        if derr ~= nil then error(derr, 0) end
        id, created = oldest, false
      end
    end
    rex.client.queue("session.select", { session_id = id })
    return { session_id = id, created = created }
  end,
}

-- Runs before removal. Closing straight away would kill a `wt remove` run from
-- the worktree's own session, so a detached watcher closes the sessions once
-- the folder is gone, or gives up after ten minutes if removal failed.
local rex_bin = os.getenv("HOME") .. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
local close_when_gone = [[
rex=$1 dir=$2; shift 2
i=0; while [ -e "$dir" ]; do i=$((i + 1)); [ $i -gt 600 ] && exit 0; sleep 1; done
for s; do "$rex" api call -s "$s" session.destroy "{\"session_id\":\"$s\"}"; done
]]

rex.action{
  name  = "worktree_session_close",
  title = "Close Worktree Session",
  args  = { path = "string" },
  run   = function(ctx, args)
    local ids = worktree_sessions(ctx, args.path)
    if #ids == 0 then return { closing = 0 } end
    local argv = { "/bin/sh", "-c", close_when_gone, "sh", rex_bin, args.path }
    for _, id in ipairs(ids) do argv[#argv + 1] = id end
    local _, err = rex.exec.start(argv, { detach = true, stdout = false, stderr = false })
    if err ~= nil then error(err, 0) end
    return { closing = #ids }
  end,
}

-- Lists the pane's repository's worktrees, most recently committed first,
-- and goes to the chosen one's session. The primary worktree is left out, as
-- in the Worktrunk hook.
rex.action{
  name     = "worktree_switch",
  title    = "Switch Worktree",
  keywords = "worktrunk worktree session switch branch",
  run      = function(ctx)
    local dir = block_dir(ctx)
    local git = function(argv)
      local r = rex.exec(argv, { cwd = dir, timeout = 15 })
      if not r.ok then error(r.stderr ~= "" and r.stderr:gsub("%s+$", "") or "git failed", 0) end
      return r.stdout
    end

    local trees = {}
    for entry in (git({ "/usr/bin/git", "worktree", "list", "--porcelain" }) .. "\n"):gmatch("(.-)\n\n") do
      local path = entry:match("^worktree ([^\n]+)")
      if path ~= nil and not entry:find("\nprunable") then
        trees[#trees + 1] = { path = path, branch = entry:match("\nbranch refs/heads/([^\n]+)") }
      end
    end
    table.remove(trees, 1)

    local dates = {}
    for line in git({ "/usr/bin/git", "for-each-ref", "refs/heads/",
      "--format=%(refname:short)|%(committerdate:unix)|%(committerdate:relative)" }):gmatch("[^\n]+") do
      local name, unix, when = line:match("^(.-)|(.-)|(.*)$")
      dates[name] = { unix = tonumber(unix), when = when }
    end
    table.sort(trees, function(a, b)
      local da, db = a.branch and dates[a.branch], b.branch and dates[b.branch]
      return (da and da.unix or 0) > (db and db.unix or 0)
    end)

    local open = session_folders(ctx)
    local items = {}
    for _, t in ipairs(trees) do
      if #items >= 2000 then break end
      local has_session = false
      for _, s in ipairs(open) do
        if inside(s.cwd, t.path) then has_session = true end
      end
      local when = t.branch and dates[t.branch] and dates[t.branch].when
      items[#items + 1] = {
        id       = t.path,
        title    = t.path:match("([^/]+)$"),
        subtitle = t.branch or "detached",
        icon     = has_session and "terminal" or "branch",
        detail   = has_session and (when and "session · " .. when or "session") or when,
      }
    end

    local path, reason = rex.ui.pick{ title = "Switch worktree", placeholder = "Filter worktrees", items = items }
    if path == nil then
      if reason == "cancelled" then return end
      error("worktree picker: " .. tostring(reason), 0)
    end
    local _, err = rex.invoke("worktree_session", { path = path })
    if err ~= nil then error(err, 0) end
  end,
}

-- Cmd+Shift+L never reaches Rex on this Mac; another app takes it.
rex.bind("alt+cmd+l", "linear_open")
rex.bind("alt+cmd+g", "github_pr_open")
rex.bind("alt+cmd+w", "worktrees_open")
rex.bind("alt+cmd+b", "worktree_switch")
