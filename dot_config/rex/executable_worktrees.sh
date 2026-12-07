#!/bin/sh
# Live table of the worktrees of the repo in $1, newest commit first, redrawn
# every $2 seconds (default 10). Reads only git refs, so it skips the per-worktree
# `git status` that makes `wt list` take seconds with many worktrees.
cd "$1" || exit 1
interval="${2:-10}"

table() {
  git for-each-ref refs/heads/ --format='%(refname:short)	%(committerdate:unix)	%(committerdate:relative)	%(upstream:track,nobracket)	%(contents:subject)'
  echo '--'
  git worktree list --porcelain
}

printf '\033[?25l'  # hide the cursor while the table is up
trap 'printf "\033[?25h"; exit' INT TERM
while true; do
  out=$(table | awk -F '\t' -v cols="$(tput cols)" -v primary="$(git rev-parse --path-format=absolute --git-common-dir | sed 's|/\.git$||')" '
    !worktrees && $0 == "--" { worktrees = 1; next }
    !worktrees { unix[$1] = $2; age[$1] = $3; track[$1] = $4; subject[$1] = $5; next }
    /^worktree / { path = substr($0, 10); n++; paths[n] = path; br[n] = "(detached)" }
    /^branch refs\/heads\// { br[n] = substr($0, 19) }
    END {
      w = 6
      for (i = 1; i <= n; i++) if (length(br[i]) > w) w = length(br[i])
      if (w > 48) w = 48
      for (i = 1; i <= n; i++) order[i] = i
      for (i = 2; i <= n; i++) for (j = i; j > 1 && unix[br[order[j]]] + 0 > unix[br[order[j-1]]] + 0; j--) {
        t = order[j]; order[j] = order[j-1]; order[j-1] = t
      }
      printf "\033[1m  %-" w "s  %-15s  %-18s  %s\033[0m\n", "Branch", "Age", "Upstream", "Message"
      for (k = 1; k <= n; k++) {
        i = order[k]; b = br[i]
        mark = paths[i] == primary ? "^" : "+"
        line = sprintf("%s %-" w "s  %-15s  %-18s  %s", mark, substr(b, 1, w), age[b], track[b], subject[b])
        print substr(line, 1, cols)
      }
    }')
  printf '\033[H\033[2J%s\n\n\033[2mUpdated %s · every %ss · Ctrl-C to stop\033[0m' \
    "$out" "$(date +%H:%M:%S)" "$interval"
  sleep "$interval"
done
