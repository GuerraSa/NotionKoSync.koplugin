#!/usr/bin/env bash
# Applies .github/rulesets/main.json to this repo's GitHub copy (DECISIONS #2): no deletion, no force push,
# pull requests only, no bypass. Run again after changing the file: it updates the ruleset in place.
#
#   scripts/setup-github.sh                         the ruleset as the file has it
#   scripts/setup-github.sh ci/gitlab/gitlab.com    also require that status (GitLab's, docs/CI.md)
#
# Never require the `checks` job: docs-only pushes skip it, and their pull requests would wait forever.
set -u
for arg in "$@"; do
  case $arg in -* | "")
    echo "Usage: scripts/setup-github.sh [status to require]...   (it takes no options; nothing was changed)" >&2
    exit 2 ;;
  esac
done
cd "$(dirname "$0")/.." || exit 1
py=${PYTHON:-}; [ -n "$py" ] || { python3 -c '' 2>/dev/null && py=python3 || py=python; }  # Windows' python3 stub fails -c
repo=$(gh repo view --json nameWithOwner -q .nameWithOwner) || { echo "gh can't see this repo: push it to GitHub and sign in with gh first" >&2; exit 1; }
body=$("$py" - "$@" <<'PY'
import json, sys
ruleset = json.load(open(".github/rulesets/main.json"))
if sys.argv[1:]:
    ruleset["rules"].append({"type": "required_status_checks", "parameters": {
        "strict_required_status_checks_policy": False, "do_not_enforce_on_create": False,
        "required_status_checks": [{"context": c} for c in sys.argv[1:]]}})
print(json.dumps(ruleset))
PY
) || exit 1
name=$("$py" -c 'import json; print(json.load(open(".github/rulesets/main.json"))["name"])')
id=$(gh api "repos/$repo/rulesets" --jq ".[] | select(.name == \"$name\") | .id") || exit 1
if [ -n "$id" ]; then
  echo "$body" | gh api -X PUT "repos/$repo/rulesets/$id" --input - > /dev/null && echo "Updated the ruleset \"$name\" on $repo."
else
  echo "$body" | gh api -X POST "repos/$repo/rulesets" --input - > /dev/null && echo "Made the ruleset \"$name\" on $repo."
fi
