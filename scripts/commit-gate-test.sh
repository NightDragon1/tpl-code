#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Tests scripts/commit-gate.sh in a throwaway repository, with a stub for
# gitleaks: it fails when a staged line holds hunter2. Run it after every
# change of commit-gate.sh.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
while IFS= read -r v; do unset "$v"; done < <(env | awk -F= '/^GIT_/ { print $1 }')
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME=$tmp GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid \
  GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
cat >"$tmp/gitleaks" <<'SH'
#!/bin/sh
! git diff --cached | grep -q hunter2
SH
chmod 755 "$tmp/gitleaks"
export GITLEAKS=$tmp/gitleaks
r="$tmp/a repo"
git init -q -b main "$r"
cd "$r"
mkdir scripts acceptance
touch acceptance/.gitkeep
cp "$root/scripts/commit-gate.sh" "$root/scripts/check-guard.sh" scripts/
# shellcheck disable=SC2016 # make expands it
# check is red while the file red is there; it also stops on a GIT_DIR of the hook.
printf '%s\n' 'lint: ; @test ! -e nolint' \
  'check: lint guard ; @echo "ok   one"; test -z "$$GIT_DIR$$GIT_INDEX_FILE" && { test ! -e red || { echo "FAIL two"; false; }; }' \
  'guard: ; @bash scripts/check-guard.sh' \
  'hooks: ; @bash scripts/commit-gate.sh install' >Makefile
make -s hooks
make -s hooks # twice changes nothing

fails=0
try() { # ok|stop, name, git commit arguments
  local want=$1 name=$2 got=ok
  shift 2
  git commit -q "$@" >"$tmp/log" 2>&1 || got=stop
  if [ "$got" = "$want" ]; then echo "ok   $name"; else echo "FAIL $name: $got, wanted $want"; cat "$tmp/log"; fails=1; fi
  git reset -q --hard && git clean -qfd
}
says() { # name, lines of the last commit's output, pattern it has, pattern it lacks
  if [ "$(wc -l <"$tmp/log")" -le "$2" ] && grep -qE "$3" "$tmp/log" && ! grep -qE "$4" "$tmp/log"; then
    echo "ok   $1"
  else echo "FAIL $1:"; cat "$tmp/log"; fails=1; fi
}
git add -A
try ok "first commit, green" -m "chore: start"
says "green: one line with the guard's numbers" 1 '^commit gate: make check green \(guard: 0 red, 0 allowed, 0 warnings\)$' '^ok'
echo hunter2 >f; git add f
try stop "secret in the staged changes" -m "feat: f"
touch red; echo 1 >f; git add f
try stop "red check" -m "feat: f"
says "red: the failure and the log, no passed test" 6 '^FAIL two$' '^ok'
if grep -q '^ok   one$' .git/commit-gate.log; then echo "ok   red: the whole output is in the log"; else echo "FAIL no whole output in .git/commit-gate.log"; fails=1; fi
touch red; echo 1 >acceptance/a; git add acceptance
try stop "red test without the trailer" -m "test: a"
touch red; echo 1 >acceptance/a; git add acceptance
try ok "red test with the trailer" -m "test: a" -m "Expected-Red: FB-1"
says "expected red: one line" 1 '^commit gate: expected red \(FB-1\), make lint guard green \(guard: ' '^ok'
touch red nolint; echo 2 >acceptance/a; git add acceptance
try stop "red test with the trailer, lint red" -m "test: a" -m "Expected-Red: FB-1"
touch red; echo 2 >acceptance/a; echo 1 >f; git add acceptance f
try stop "trailer with another file" -m "test: a" -m "Expected-Red: FB-1"
touch red; git mv Makefile acceptance/Makefile; cp acceptance/Makefile .
try stop "trailer, a file moved into the tests" -m "test: a" -m "Expected-Red: FB-1"
echo 2 >acceptance/a; git add acceptance
try stop "trailer without an ID" -m "test: a" -m "Expected-Red: soon"
echo 2 >acceptance/a; git add acceptance
try stop "Expected-Red outside the trailer" -m "test: a" -m "Expected-Red: FB-1" -m "More text."

# The guard runs in the gate, also for a red test; it sees the message and the
# index of the commit (git commit -a). The directive is put together, see check-guard-test.sh.
skip="t.Sk""ip()"
echo "$skip" >>acceptance/a
try stop "guard: test skipped, git commit -a" -am "test: a"
echo "$skip" >>acceptance/a
try stop "guard: test skipped, Expected-Red" -am "test: a" -m "Expected-Red: FB-1"
echo "$skip" >>acceptance/a
try ok "guard: test skipped, Guard-Allow" -am "test: a" -m "Guard-Allow: needs a server"
says "guard: the exception shows as a number" 1 'guard: 0 red, 1 allowed, 0 warnings' '^ok'
touch red; echo "$skip" >>acceptance/a
try ok "guard: Expected-Red and Guard-Allow" -am "test: a" -m "Expected-Red: FB-1
Guard-Allow: needs a server"
rm acceptance/a
try stop "guard: test file deleted, git commit <path>" -m "test: a" acceptance/a

export GITLEAKS=$tmp/none
echo 1 >f; git add f
try stop "gitleaks missing" -m "feat: f"
export GITLEAKS=$tmp/gitleaks

# A worktree runs its own copy through the shared hook.
git worktree add -q "$tmp/wt" -b wt
cd "$tmp/wt"
touch red; echo 1 >f; git add f
try stop "worktree: red check" -m "feat: f"
echo 1 >f; git add f
try ok "worktree: green check" -m "feat: f"
git rm -q acceptance/a
try stop "worktree: guard" -m "test: a"
cd "$r"

# A hook of somebody else stays.
echo '#!/bin/sh' >.git/hooks/pre-commit
if make -s hooks 2>/dev/null; then echo "FAIL foreign hook overwritten"; fails=1; else echo "ok   foreign hook stays"; fi
exit "$fails"
