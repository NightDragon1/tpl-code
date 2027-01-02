#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Prints true if a pull request or a push to main touches more than
# documentation, else false. Everything else (maint/**, tags, releases, nightly,
# manual) always runs in full. So does whatever cannot be decided: a diff error,
# a missing base, a new branch. A documentation file that a test reads
# (README, Docker Hub texts, everything below a folder fixtures) stays code: list it
# in the second pattern.
# Push to main (BEFORE: the commit main was on, TOKEN: the job token): false only
# if the checks of BEFORE are green. On top of a red or unfinished commit the
# push runs in full, or a text change would turn a red main green.
#
# ci-scope.sh red prints, for the job outputs, whether the last commit of a pull
# request (HEAD_SHA: the head of the pull request; HEAD may be its test merge) is a
# red test commit (scripts/commit-gate.sh):
#   red_commit=true      it carries a trailer Expected-Red: never ready to merge
#   red_only=true        and only its own tests run: the trailer has a valid ID and
#                        the commit changes only test files (is_test)
#   red_tests=FILES      the added or changed test files outside acceptance/
#   red_acceptance=FILES those below acceptance/, without SHA256SUMS
# Empty values mean no. Whatever cannot be decided runs in full: a merge commit, no
# parent, a diff error, no test file left, a file name with other characters than
# A-Z a-z 0-9 . _ / -. A red test commit is never documentation only.
set -euo pipefail
# shellcheck source=scripts/commit-gate.sh
source "$(dirname "$0")/commit-gate.sh"

red_commit='' red_only='' red_tests='' red_acceptance=''
red_scope() {
  local ids v f all tests='' acceptance=''
  [ "${GITHUB_EVENT_NAME:-}" = pull_request ] && [[ ${HEAD_SHA:-} =~ ^[0-9a-f]{40,64}$ ]] || return 0
  ids=$(git show -s --format=%B "$HEAD_SHA" 2>/dev/null | git interpret-trailers --parse | grep -i '^Expected-Red:') || return 0
  red_commit=true
  while IFS= read -r v; do
    [[ $v == "Expected-Red: "* ]] && is_red_id "${v#Expected-Red: }" || return 0
  done <<<"$ids"
  # The commit and exactly one parent.
  [ "$(git rev-list --parents -n 1 "$HEAD_SHA" 2>/dev/null | wc -w)" = 2 ] || return 0
  all=$(git diff --name-only --no-renames "$HEAD_SHA^" "$HEAD_SHA" 2>/dev/null) && [ -n "$all" ] || return 0
  while IFS= read -r f; do
    [[ $f =~ ^[A-Za-z0-9._/][A-Za-z0-9._/-]*$ ]] && is_test "$f" || return 0
    git cat-file -e "$HEAD_SHA:$f" 2>/dev/null || continue   # deleted
    case $f in
      acceptance/SHA256SUMS) ;;
      acceptance/*) acceptance="$acceptance $f" ;;
      *) tests="$tests $f" ;;
    esac
  done <<<"$all"
  [ -n "$tests$acceptance" ] || return 0
  red_only=true red_tests=${tests# } red_acceptance=${acceptance# }
}
red_scope
case ${1:-} in
  '') ;;
  red)
    printf 'red_commit=%s\nred_only=%s\nred_tests=%s\nred_acceptance=%s\n' \
      "$red_commit" "$red_only" "$red_tests" "$red_acceptance"
    exit 0 ;;
  *) die "usage: ci-scope.sh [red]" ;;
esac

before_green() {
  local url=${GITHUB_API_URL:-$GITHUB_SERVER_URL/api/v1}/repos/$GITHUB_REPOSITORY/commits/$BEFORE auth=()
  [ -z "${TOKEN:-}" ] || auth=(-H "Authorization: token $TOKEN")
  if [ "${GITHUB_SERVER_URL:-}" = https://github.com ]; then
    curl -fsS --max-time 20 "${auth[@]}" "$url/check-runs?per_page=100" |
      jq -e '.total_count > 0 and .total_count <= 100 and
        all(.check_runs[]; .conclusion == "success" or .conclusion == "skipped" or .conclusion == "neutral")'
  else
    curl -fsS --max-time 20 "${auth[@]}" "$url/status" | jq -e '.state == "success"'
  fi >/dev/null 2>&1
}

code=true changed=''
case ${GITHUB_EVENT_NAME:-} in
  pull_request) changed=$(git diff --name-only --no-renames "origin/${GITHUB_BASE_REF:-main}...HEAD" 2>/dev/null) || changed='' ;;
  push)
    if [ "${GITHUB_REF:-}" = refs/heads/main ] && [[ ${BEFORE:-} =~ ^[0-9a-f]{40,64}$ ]]; then
      changed=$(git diff --name-only --no-renames "$BEFORE" HEAD 2>/dev/null) || changed=''
    fi ;;
esac
if [ -z "$red_commit" ] && [ -n "$changed" ] && ! grep -qvE '(\.md$|^docs/|^LICENSE)' <<<"$changed" &&
  ! grep -qE '^(README(\.forgejo)?\.md$|deploy/dockerhub/)|(^|/)fixtures/' <<<"$changed"; then
  if [ "$GITHUB_EVENT_NAME" = pull_request ] || before_green; then code=false; fi
fi
echo "$code"
