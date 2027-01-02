#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Tests secret-scan.sh in a throwaway repository with a fake gitleaks. It reads the
# commits with git log as gitleaks does, finds the word "hunter2" in them, and like
# gitleaks it exits 0 when git log fails. Needs no gitleaks.
set -euo pipefail
while IFS= read -r v; do unset "$v"; done < <(env | awk -F= '/^(GIT|GITHUB)_/ { print $1 }')
unset EVENT REF BASE BEFORE
script=$(cd "$(dirname "$0")" && pwd)/secret-scan.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME=$tmp RUNNER_TEMP=$tmp GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid \
  GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
cat >"$tmp/gitleaks" <<'SH'
#!/usr/bin/env bash
for a in "$@"; do case $a in --log-opts=*) opts=${a#*=} ;; esac; done
while [ "$1" != --report-path ]; do shift; done
report=$2
echo "range: $opts"
[ -z "${SILENT:-}" ] || exit 0
# shellcheck disable=SC2086 # several options in one word, as in gitleaks
if ! out=$(git log -p -U0 --format='commit %H' $opts 2>&1); then
  echo "ERR [git] $out"; echo "INF 0 commits scanned."; exit 0
fi
echo "INF $(grep -c '^commit ' <<<"$out") commits scanned."
c=$(awk '/^commit / { c = $2 } /^\+.*hunter2/ { print c; exit }' <<<"$out")
[ -n "$c" ] || exit 0
printf '[{"RuleID":"fake","File":"f","StartLine":1,"Commit":"%s","Secret":"hunter2"}]' "$c" >"$report"
exit 1
SH
chmod +x "$tmp/gitleaks"
git init -q -b main "$tmp/r"
cd "$tmp/r"
commit() { echo "$1" >f; git add -A; git commit -qm "$1"; git rev-parse HEAD; }
fails=0
check() { # name, exit, text, variables
  local name=$1 want=$2 text=$3 out rc=0
  shift 3
  out=$(env "$@" bash "$script" 2>&1) || rc=$?
  if [ "$rc" = "$want" ] && grep -qF -- "$text" <<<"$out" && ! grep -q hunter2 <<<"$out"; then echo "ok   $name"
  else echo "FAIL $name: exit $rc, want $want and '$text'"; printf '%s\n' "$out" | sed 's/^/  /'; fails=$((fails + 1)); fi
}
push=(EVENT=push REF=refs/heads/main)
gone=1111111111111111111111111111111111111111
start=$(commit start); two=$(commit two)
check "push, clean" 0 "range: $start..HEAD" "${push[@]}" BEFORE="$start"
check "push, one commit scanned" 0 "INF 1 commits scanned." "${push[@]}" BEFORE="$start"
check "head, clean" 0 "INF 2 commits scanned."
check "push, BEFORE is gone, clean" 0 "range: HEAD" "${push[@]}" BEFORE="$gone"
check "push, first push" 0 "range: HEAD" "${push[@]}" BEFORE=0000000000000000000000000000000000000000
check "push, no BEFORE" 0 "range: HEAD" "${push[@]}"
check "push, nothing new" 0 "range: HEAD" "${push[@]}" BEFORE="$two"
check "push to maint" 0 "range: HEAD" EVENT=push REF=refs/heads/maint/1.4.1 BEFORE="$start"
check "tag" 0 "range: HEAD" EVENT=push REF=refs/tags/v1.4 BEFORE="$start"
check "called from a release" 0 "range: HEAD" EVENT=workflow_call REF=refs/tags/v1.4
secret=$(commit hunter2); gonefile=$(commit clean)
check "push, secret in a new commit" 1 "::error::fake in f:1 commit $secret" "${push[@]}" BEFORE="$two"
check "push, BEFORE is gone, secret in the history" 1 "::error::fake in f:1 commit $secret" "${push[@]}" BEFORE="$gone"
check "push, secret is older" 0 "range: $secret..HEAD" "${push[@]}" BEFORE="$secret"
check "head, secret in the history" 1 "::error::fake in f:1 commit $secret"
check "pull request, secret in an earlier commit" 1 "::error::fake in f:1 commit $secret" EVENT=pull_request BASE="$two"
check "pull request, range" 0 "range: --remerge-diff $secret..HEAD" EVENT=pull_request BASE="$secret"
check "pull request, no merge base" 1 "::error::no merge base" EVENT=pull_request BASE="$gone"
check "pull request, no BASE" 1 "::error::no merge base" EVENT=pull_request
check "pull request, no commit" 1 "::error::no commit to scan" EVENT=pull_request BASE="$gonefile"
check "gitleaks prints no number of commits" 1 "::error::gitleaks could not read every commit" SILENT=1
# The report of an earlier scan is not taken for this one.
git checkout -q "$two"
check "no old findings" 0 "INF 2 commits scanned."
mkdir "$tmp/bin"
# shellcheck disable=SC2016 # for the fake script
printf '#!/bin/sh\n[ "$1" != log ] || { echo "fatal: broken" >&2; exit 128; }\nexec "%s" "$@"\n' "$(command -v git)" >"$tmp/bin/git"
chmod +x "$tmp/bin/git"
broken=("PATH=$tmp/bin:$PATH")
unread="::error::gitleaks could not read every commit"
check "head, git log fails" 1 "$unread" "${broken[@]}"
check "push, git log fails" 1 "$unread" "${broken[@]}" "${push[@]}" BEFORE="$start"
check "pull request, git log fails" 1 "$unread" "${broken[@]}" EVENT=pull_request BASE="$start"
mv .git .git.off
check "no repository" 1 "$unread"
[ "$fails" = 0 ] || { echo "$fails failed"; exit 1; }
