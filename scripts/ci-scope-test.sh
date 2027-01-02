#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Tests scripts/ci-scope.sh in a throwaway repository, with a stub for curl that
# answers with the file $tmp/answer or fails. Run it after every change of ci-scope.sh.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
while IFS= read -r v; do unset "$v"; done < <(env | awk -F= '/^(GIT|GITHUB)_/ { print $1 }')
unset BEFORE TOKEN HEAD_SHA
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME=$tmp GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid \
  GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
mkdir "$tmp/bin"
printf '#!/bin/sh\nexec cat "%s/answer"\n' "$tmp" >"$tmp/bin/curl"
chmod 755 "$tmp/bin/curl"
export PATH=$tmp/bin:$PATH GITHUB_REPOSITORY=o/r
git init -q -b main "$tmp/r"
cd "$tmp/r"
mkdir docs src
echo 1 >src/a.sh; echo 1 >README.md; echo 1 >CHANGELOG.md
git add -A; git commit -qm start
base=$(git rev-parse HEAD)
git update-ref refs/remotes/origin/main "$base"

fails=0
state() { printf '{"state":"%s"}' "$1" >"$tmp/answer"; }
run() { # true|false, name, variables
  local want=$1 name=$2 got
  shift 2
  got=$(env "$@" "$root/scripts/ci-scope.sh")
  if [ "$got" = "$want" ]; then echo "ok   $name"; else echo "FAIL $name: $got, wanted $want"; fails=1; fi
}
commit() { # files to change, on top of the first commit
  local f
  git reset -q --hard "$base"
  mkdir -p docs
  for f in "$@"; do echo 2 >"$f"; done
  git add -A
  git commit -qm change
}
pr=(GITHUB_EVENT_NAME=pull_request GITHUB_BASE_REF=main)
push=(GITHUB_EVENT_NAME=push GITHUB_REF=refs/heads/main BEFORE="$base" GITHUB_SERVER_URL=https://forge.invalid)
hub=(GITHUB_EVENT_NAME=push GITHUB_REF=refs/heads/main BEFORE="$base" GITHUB_SERVER_URL=https://github.com)
state success

commit CHANGELOG.md docs/x.txt
run false "pull request, documentation" "${pr[@]}"
run false "main, documentation on a green commit" "${push[@]}"
state failure; run true "main, documentation on a red commit" "${push[@]}"
state pending; run true "main, documentation on an unfinished commit" "${push[@]}"
rm "$tmp/answer"; run true "main, no answer from the forge" "${push[@]}"
state success
run true "main, no commit before" "${push[@]}" BEFORE=0000000000000000000000000000000000000000
run true "main, commit before is unknown" "${push[@]}" BEFORE=1111111111111111111111111111111111111111
run true "main, BEFORE is missing" "${push[@]}" BEFORE=
run true "maintenance branch, documentation" "${push[@]}" GITHUB_REF=refs/heads/maint/1.4.1
run true "tag, documentation" "${push[@]}" GITHUB_REF=refs/tags/v1.4
run true "called from a release" "${push[@]}" GITHUB_EVENT_NAME=workflow_call
run true "manual start" "${push[@]}" GITHUB_EVENT_NAME=workflow_dispatch
echo '{"total_count":2,"check_runs":[{"conclusion":"success"},{"conclusion":"skipped"}]}' >"$tmp/answer"
run false "GitHub, main, green checks before" "${hub[@]}"
echo '{"total_count":2,"check_runs":[{"conclusion":"success"},{"conclusion":null}]}' >"$tmp/answer"
run true "GitHub, main, unfinished checks before" "${hub[@]}"
echo '{"total_count":0,"check_runs":[]}' >"$tmp/answer"
run true "GitHub, main, no checks before" "${hub[@]}"
state success

commit CHANGELOG.md src/a.sh
run true "pull request, code and documentation" "${pr[@]}"
run true "main, code and documentation" "${push[@]}"
commit README.md
run true "main, a document that a test reads" "${push[@]}"
git reset -q --hard "$base"; mkdir -p tests/fixtures/a; echo 2 >tests/fixtures/a/process.md; git add -A; git commit -qm fixture
run true "pull request, a document among the fixtures" "${pr[@]}"
run true "main, a document among the fixtures" "${push[@]}"
git reset -q --hard "$base"; mkdir -p docs; git mv src/a.sh docs/a.md; git commit -qm move
run true "pull request, code moved into the documentation" "${pr[@]}"
run true "main, code moved into the documentation" "${push[@]}"
# Two commits in one push: the code in the first one counts.
commit src/a.sh
echo 2 >CHANGELOG.md; git commit -qam docs
run true "main, code in an earlier commit of the push" "${push[@]}"

# ci-scope.sh red: the last commit is a red test commit.
red() { # name, red_commit, red_only, red_tests, red_acceptance, variables
  local name=$1 want got
  want=$(printf 'red_commit=%s\nred_only=%s\nred_tests=%s\nred_acceptance=%s' "$2" "$3" "$4" "$5")
  shift 5
  got=$(env "$@" "$root/scripts/ci-scope.sh" red)
  if [ "$got" = "$want" ]; then echo "ok   $name"; else printf 'FAIL %s:\n%s\nwanted\n%s\n' "$name" "$got" "$want"; fails=1; fi
}
# In both forms: HEAD is the head of the pull request (Forgejo) or its test merge (GitHub).
both() { # as red, without variables; HEAD is the last commit of the pull request
  local head
  head=$(git rev-parse HEAD)
  red "$1, head" "${@:2}" "${pr[@]}" HEAD_SHA="$head"
  git checkout -q --detach origin/main
  git merge -q --no-ff -m "test merge" "$head"
  red "$1, test merge" "${@:2}" "${pr[@]}" HEAD_SHA="$head"
  git checkout -q main
}
start() { git reset -q --hard "$base"; mkdir -p acceptance scripts tests docs; }
put() { local f; for f in "$@"; do mkdir -p "$(dirname "./$f")"; echo "$RANDOM$RANDOM" >"$f"; done; git add -A; }
trailer="Expected-Red: FB-1"
# main has moved on, so the test merge is a commit of its own.
start; put src/other.sh; git commit -qm other; git update-ref refs/remotes/origin/main HEAD

start; put src/a.sh; git commit -qm code; put scripts/a-test.sh acceptance/b.test.ts
git commit -qm test -m "$trailer"
both "red test commit on top of code" true true scripts/a-test.sh acceptance/b.test.ts
run true "red test commit, not documentation" "${pr[@]}" HEAD_SHA="$(git rev-parse HEAD)"
red "red test commit, push" '' '' '' '' "${push[@]}" HEAD_SHA="$(git rev-parse HEAD)"
red "red test commit, called from a release" '' '' '' '' GITHUB_EVENT_NAME=workflow_call HEAD_SHA="$(git rev-parse HEAD)"
red "no head of the pull request" '' '' '' '' "${pr[@]}"
red "unknown head of the pull request" '' '' '' '' "${pr[@]}" HEAD_SHA=1111111111111111111111111111111111111111
put src/a.sh; git commit -qm fix
both "the fix after the red test" '' '' '' ''
start; put acceptance/b.md; git commit -qm test -m "$trailer"
both "a test that looks like documentation" true true '' acceptance/b.md
run true "a test that looks like documentation is no documentation" "${pr[@]}" HEAD_SHA="$(git rev-parse HEAD)"
start; put acceptance/b-test.sh acceptance/SHA256SUMS; git commit -qm test -m "$trailer"
both "the checksums are no test" true true '' acceptance/b-test.sh
start; put acceptance/SHA256SUMS; git commit -qm test -m "$trailer"
both "only the checksums" true '' '' ''
start; put tests/a.py tests/b.py; git commit -qm test -m "$trailer
Expected-Red: REQ-A-2"
both "two trailers, two files" true true 'tests/a.py tests/b.py' ''
start; put tests/a.py; git commit -qm test
both "no trailer" '' '' '' ''
start; put tests/a.py; git commit -qm test -m "$trailer" -m "More text."
both "not in the trailer" '' '' '' ''
start; put tests/a.py; git commit -qm test -m "Expected-Red: soon"
both "trailer without an ID" true '' '' ''
start; put tests/a.py src/a.sh; git commit -qm test -m "$trailer"
both "trailer with another file" true '' '' ''
start; put tests/a.py tests/b.py; git commit -qm tests; git rm -q tests/a.py; git commit -qm test -m "$trailer"
both "only a deleted file" true '' '' ''
git mv tests/b.py tests/c.py; git commit -qm test -m "$trailer"
both "a renamed test" true true tests/c.py ''
start; put "tests/a b.py"; git commit -qm test -m "$trailer"
both "blank in the file name" true '' '' ''
start; put "tests/a;b.py"; git commit -qm test -m "$trailer"
both "special character in the file name" true '' '' ''
start; put tests/ä.py; git commit -qm test -m "$trailer"
both "umlaut in the file name" true '' '' ''
start; put ./-a-test.sh; git commit -qm test -m "$trailer"
both "file name that looks like an option" true '' '' ''
start; git checkout -q -b side; put tests/a.py; git commit -qm side; git checkout -q main; put tests/b.py; git commit -qm main
git merge -q --no-ff -m "merge" -m "$trailer" side
both "merge commit" true '' '' ''
git checkout -q --orphan alone; git rm -rqf .; mkdir -p tests; put tests/a.py; git commit -qm test -m "$trailer"
red "no parent" true '' '' '' "${pr[@]}" HEAD_SHA="$(git rev-parse HEAD)"
exit "$fails"
