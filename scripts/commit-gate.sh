#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# The gate before every commit; the CI checks the same again after the push.
#   commit-gate.sh install            puts both hooks into this clone, for all
#                                     its worktrees (make hooks; Claude Code
#                                     runs it at the start of every session)
#   commit-gate.sh pre-commit         secret scan of the staged changes
#   commit-gate.sh commit-msg <file>  make check; only make lint guard for a red test
# Green prints one line. Red prints the end of the output without the lines of
# passed tests; the whole output is in commit-gate.log in the git directory.
# Red test first: a commit with the trailer "Expected-Red: <ID>" in its message
# may be red, but only changes test files (is_test below). The fix follows in
# a commit of its own.
# make guard (scripts/check-guard.sh) runs in both cases; its exception is the
# trailer "Guard-Allow: <reason>". It sources this file for is_test.
# The installed hooks only call this script, so each worktree runs its own copy.
# gitleaks: from PATH, else ~/.local/bin; the variable GITLEAKS overrides both.
set -euo pipefail
die() { echo "commit gate: $*" >&2; exit 1; }

# Test files of the project; phase 2b adapts the list to the technology.
is_test() {
  case $1 in
    acceptance/* | tests/* | test/* | e2e/* | */tests/* | */e2e/*) return 0 ;;
    *_test.go | *.test.* | *.spec.* | *-test.sh | test_*.py | */test_*.py) return 0 ;;
  esac
  return 1
}

# ID of the trailer "Expected-Red: <ID>"; scripts/ci-scope.sh uses it too.
is_red_id() { [[ $1 =~ ^[A-Z]+(-[A-Z0-9]+)*-[0-9]+$ ]]; }

install_hooks() {
  local dir h
  dir=$(git rev-parse --git-path hooks)
  mkdir -p "$dir"
  for h in pre-commit commit-msg; do
    if [ -e "$dir/$h" ] && ! grep -q 'scripts/commit-gate\.sh' "$dir/$h"; then
      die "$dir/$h exists and is not from this script; nothing changed there"
    fi
    # The new file takes the old one's place in one step: worktrees may commit meanwhile.
    # shellcheck disable=SC2016 # expands when the hook runs
    printf '#!/bin/sh\nexec bash "$(git rev-parse --show-toplevel)/scripts/commit-gate.sh" %s "$@"\n' "$h" >"$dir/$h.$$"
    chmod 755 "$dir/$h.$$"
    mv -f "$dir/$h.$$" "$dir/$h"
  done
}

scan() {
  local gl=${GITLEAKS:-}
  [ -n "$gl" ] || gl=$(command -v gitleaks || echo "$HOME/.local/bin/gitleaks")
  [ -x "$gl" ] || die "gitleaks is missing ($gl); install it, version and checksum as in the job secrets of ci.yml"
  "$gl" git --pre-commit --staged --redact --no-banner --log-level warn . ||
    die "a secret in the staged changes, or the scan failed (gitleaks git --pre-commit --staged --redact --verbose shows it)"
}

# What failed: the output without passed tests, its last 40 lines.
failed_part() {
  grep -vE '^[[:space:]]*(ok[[:space:]]|PASS([[:space:]]|$)|--- (PASS|SKIP)|=== |\?[[:space:]]|✓|✔)' "$1" | tail -n 40
}

message() { # file of the commit message
  local ids files f v log guard note='' targets=(check)
  ids=$(git interpret-trailers --parse <"$1" | sed -n 's/^Expected-Red: *//p')
  if grep -qi '^Expected-Red' "$1" && [ -z "$ids" ]; then
    die "Expected-Red has to be a trailer: last paragraph of the message, \"Expected-Red: <ID>\""
  fi
  if [ -n "$ids" ]; then
    while IFS= read -r v; do
      is_red_id "$v" || die "Expected-Red: \"$v\" is no ID such as FB-3"
    done <<<"$ids"
    files=$(git diff --cached --name-only --no-renames)
    while IFS= read -r f; do
      [ -z "$f" ] || is_test "$f" || die "Expected-Red, but $f is no test file; the fix needs a commit of its own"
    done <<<"$files"
    targets=(lint guard)
    note="expected red ($(paste -sd, - <<<"$ids")), "
  fi
  log=$(git rev-parse --path-format=absolute --git-path commit-gate.log)
  # The guard needs the message and the index of this commit (git commit -a has its own).
  export GUARD_MESSAGE=$1 GUARD_INDEX=${GIT_INDEX_FILE:-}
  # git sets variables that point at this clone; the tests must not inherit them.
  while IFS= read -r v; do unset "$v"; done < <(env | sed -n 's/^\(GIT_[A-Z_]*\)=.*/\1/p')
  if ! make -s "${targets[@]}" >"$log" 2>&1; then
    failed_part "$log" >&2 || true
    die "${note}make ${targets[*]} is red, no commit; whole output: $log"
  fi
  # The guard's exceptions and warnings stay visible as numbers.
  guard=$(sed -n 's/^guard: \([0-9]* red, [0-9]* allowed, [0-9]* warnings\).*/\1/p' "$log" | tail -n 1)
  echo "commit gate: ${note}make ${targets[*]} green${guard:+ (guard: $guard)}"
}

# Sourced (check-guard.sh, ci-scope.sh): only the functions.
[ "${BASH_SOURCE[0]}" = "$0" ] || return 0

cd "$(git rev-parse --show-toplevel)"
case ${1:-} in
  install) install_hooks ;;
  pre-commit) scan ;;
  commit-msg) message "${2:?message file}" ;;
  *) die "usage: commit-gate.sh install | pre-commit | commit-msg <file>" ;;
esac
