#!/bin/sh
# Opens the Linear issue for the git branch checked out in $1: Linear's
# linked-branch search, then an ENG-123 style identifier in the branch name.
set -eu

dir=${1:?usage: linear-open.sh DIR}
branch=$(git -C "$dir" branch --show-current 2>/dev/null) || branch=
case $branch in
  '' | main | master) echo "no feature branch checked out in $dir" >&2; exit 1 ;;
esac

# The Keychain item keeps the name fut gave it.
key=$(security find-generic-password -s fut-linear-api-key -w)

graphql() {
  jq -n --arg q "$1" --arg v "$2" '{query: $q, variables: {v: $v}}' |
    curl -fsS https://api.linear.app/graphql \
      -H "Authorization: $key" -H 'Content-Type: application/json' --data @-
}

url=$(graphql 'query($v: String!) { issueVcsBranchSearch(branchName: $v) { url } }' "$branch" |
  jq -r '.data.issueVcsBranchSearch.url // empty')

if [ -z "$url" ]; then
  id=$(printf '%s' "$branch" | grep -oiE '[a-z]+-[0-9]+' | head -1 | tr '[:lower:]' '[:upper:]') || id=
  [ -n "$id" ] && url=$(graphql 'query($v: String!) { issue(id: $v) { url } }' "$id" |
    jq -r '.data.issue.url // empty')
fi

[ -n "$url" ] || { echo "no Linear issue for branch $branch" >&2; exit 1; }

if [ -d /Applications/Linear.app ]; then
  url=$(printf '%s' "$url" | sed 's|^https://linear.app/|linear://|')
fi
exec open "$url"
