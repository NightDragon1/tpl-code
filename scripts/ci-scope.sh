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
set -euo pipefail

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
if [ -n "$changed" ] && ! grep -qvE '(\.md$|^docs/|^LICENSE)' <<<"$changed" &&
  ! grep -qE '^(README(\.forgejo)?\.md$|deploy/dockerhub/)|(^|/)fixtures/' <<<"$changed"; then
  if [ "$GITHUB_EVENT_NAME" = pull_request ] || before_green; then code=false; fi
fi
echo "$code"
