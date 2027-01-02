#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Secret scan of the CI (ci.yml, weekly.yml) with gitleaks from RUNNER_TEMP. Commits:
#   EVENT=pull_request   since the merge base with BASE, also what a merge commit itself
#                        adds. HEAD is the head of the pull request (Forgejo) or its
#                        test merge (GitHub). No merge base or no commit: red.
#   EVENT=push to main   BEFORE..HEAD; the whole history if that range is empty or cannot
#                        be read, e.g. because BEFORE is gone after a force push.
#   everything else      the history of HEAD, not all refs.
# Findings name rule, file, line and commit, never the value. gitleaks exits 0 when its
# git log fails, only its log says so: that is red here, and so is a log without the
# number of scanned commits.
set -euo pipefail
report=$RUNNER_TEMP/gitleaks.json log=$RUNNER_TEMP/gitleaks.log
range=(HEAD)
if [ "${EVENT:-}" = pull_request ]; then
  from=$(git merge-base "${BASE:-}" HEAD) || { echo "::error::no merge base, nothing scanned"; exit 1; }
  [ "$(git rev-list --count "$from..HEAD")" -gt 0 ] || { echo "::error::no commit to scan"; exit 1; }
  range=(--remerge-diff "$from..HEAD")
elif [ "${EVENT:-}" = push ] && [ "${REF:-}" = refs/heads/main ]; then
  if [[ "${BEFORE:-}" =~ ^[0-9a-f]{40,64}$ ]] && n=$(git rev-list --count "$BEFORE..HEAD" 2>/dev/null) && [ "$n" -gt 0 ]; then
    range=("$BEFORE..HEAD")
  else
    echo "no range from the commit before this push, scanning the whole history"
  fi
fi
rm -f "$report"
rc=0
"$RUNNER_TEMP/gitleaks" git --no-banner --redact --report-format json --report-path "$report" \
  --log-opts="${range[*]}" . >"$log" 2>&1 || rc=$?
cat "$log"
if [ -s "$report" ]; then
  jq -r '.[] | "::error::\(.RuleID) in \(.File):\(.StartLine) commit \(.Commit)"' "$report"
fi
if grep -q ERR "$log" || ! grep -q 'commits scanned' "$log"; then
  echo "::error::gitleaks could not read every commit"
  rc=1
fi
exit "$rc"
