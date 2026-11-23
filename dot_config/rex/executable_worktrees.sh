#!/bin/sh
# Live `wt list --full` for the repo in $1, redrawn every $2 seconds (default 30).
cd "$1" || exit 1
interval="${2:-30}"
printf '\033[?25l'  # hide the cursor while the table is up
trap 'printf "\033[?25h"; exit' INT TERM
while true; do
  # Render off-screen first: Worktrunk's progressive mode would blank the table
  # for the seconds it takes to fetch CI status.
  out=$(CLICOLOR_FORCE=1 COLUMNS=$(tput cols) wt list --full --no-progressive 2>&1)
  printf '\033[H\033[2J%s\n\n\033[2mUpdated %s · every %ss · Ctrl-C to stop\033[0m' \
    "$out" "$(date +%H:%M:%S)" "$interval"
  sleep "$interval"
done
