#!/usr/bin/env bash
# Every check this project has, in one command. You, the `checks` agent, GitHub Actions
# (.github/workflows/checks.yml) and GitLab (.gitlab-ci.yml) all run this, so a pass here is a pass there.
#
#   scripts/checks.sh             lint, typecheck and tests
#   scripts/checks.sh --install   install the dependencies first (CI does this)
#
# Exit 0 only when every check ran and passed. It finds the usual stacks at the repo's root by their
# lock files; edit the list at the bottom for anything else (a subfolder, an extra step).

# The template has no code yet, so finding nothing to check is fine. Set it to 0 once the project has
# code: from then on, a run that checks nothing fails instead of passing by mistake.
EMPTY_OK=0

cd "$(dirname "$0")/.." || exit 1
install=0
[ "${1:-}" = "--install" ] && install=1
failed=0 ran=0

run() { # run <name> <command...>: prints the command and its exit code, and remembers a failure
  local name=$1; shift
  echo "== $name: $*"
  "$@"
  local code=$?
  echo "== $name: exit=$code"
  [ "$name" = "${name#install}" ] && ran=$((ran + 1)) # installing isn't a check
  [ "$code" -eq 0 ] || failed=1
}

# Node, with pnpm or npm: each of these scripts that package.json has.
has_script() { node -e 'process.exit(require("./package.json").scripts?.[process.argv[1]] ? 0 : 1)' "$1"; }
node_pm=""
[ -f package-lock.json ] && node_pm=npm
[ -f pnpm-lock.yaml ] && node_pm=pnpm
if [ -n "$node_pm" ]; then
  if [ $install = 1 ]; then
    if [ $node_pm = pnpm ]; then run install pnpm install --frozen-lockfile; else run install npm ci; fi
  fi
  for s in lint typecheck test; do
    if has_script "$s"; then run "$s" $node_pm run "$s"; fi
  done
fi

# Python: pytest, in the project's venv/ or .venv/ if there is one (Scripts/ on Windows).
py=python3
python3 -c '' 2>/dev/null || py=python # Windows' python3 stub fails -c
for p in venv/bin/python venv/Scripts/python.exe .venv/bin/python .venv/Scripts/python.exe; do
  if [ -x "$p" ]; then py=$p; fi
done
if [ -f requirements.txt ] || [ -f pyproject.toml ]; then
  if [ $install = 1 ]; then
    if [ -f requirements.txt ]; then run install-python "$py" -m pip install -r requirements.txt
    else run install-python "$py" -m pip install -e ".[test]"; fi
  fi
  run pytest "$py" -m pytest
fi

# Gradle (Android, Kotlin, Java), through its wrapper when it has one. Change `test` to the tasks your
# project needs, such as `testDebugUnitTest assembleDebug`.
if [ -x gradlew ]; then
  run gradle ./gradlew --no-daemon test
elif [ -f settings.gradle.kts ] || [ -f settings.gradle ]; then
  run gradle gradle --no-daemon test
fi

# Anything else goes here, as: run <name> <command...>
# Every Lua file parses as Lua 5.1 (KOReader runs LuaJIT), then notion.lua's offline tests (DECISIONS #14).
for f in *.lua tests/*.lua; do run "syntax-$f" npx --yes luaparse@0.3.1 --quiet "$f" < /dev/null; done
# Through -e: given the file as a script, Fengari prints its error but still exits 0.
run test-notion npx --yes --package=fengari-node-cli@0.1.0 fengari -e "dofile('tests/notion_test.lua')" < /dev/null

if [ "$ran" -eq 0 ]; then
  if [ "$EMPTY_OK" = 1 ]; then
    echo "No checks yet: nothing to run. Set EMPTY_OK=0 in scripts/checks.sh once the project has code."
    exit 0
  fi
  echo "scripts/checks.sh found nothing to check. Add the project's checks at the bottom of it." >&2
  exit 1
fi
[ "$failed" -eq 0 ] && echo "All $ran checks passed." || echo "A check failed: see the exit= lines above." >&2
exit "$failed"
