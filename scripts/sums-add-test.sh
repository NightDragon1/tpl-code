#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Tests sums-add.sh in a small copy of the layout.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/scripts" "$tmp/acceptance/sub" "$tmp/other"
cp "$here/sums-add.sh" "$tmp/scripts/"
cd "$tmp"
fails=0
check() { # NAME EXIT TEXT [ARGUMENT...]: runs the script, then compares the listed names with $want
  local name=$1 exit=$2 text=$3 rc=0 out got
  shift 3
  out=$(bash scripts/sums-add.sh "$@" 2>&1) || rc=$?
  got=$(cut -c67- acceptance/SHA256SUMS | paste -sd ' ' -)
  if [ "$rc" = "$exit" ] && grep -qF -- "$text" <<<"$out" && [ "$got" = "$want" ]; then echo "ok   $name"
  else echo "FAIL $name: exit $rc, listed '$got': $out"; fails=$((fails + 1)); fi
}
want=''
check empty 0 '0 added, 0 listed'
echo a >acceptance/a_test.go; echo b >'acceptance/sub/b test.sh'; echo r >acceptance/README.md; : >acceptance/.gitkeep
want='acceptance/a_test.go acceptance/sub/b test.sh'
check new-files 0 '2 added, 2 listed'
check again 0 '0 added, 2 listed'
echo c >other/c-test.sh
want+=' other/c-test.sh'
check named-file 0 'added: other/c-test.sh' other/c-test.sh
check missing-file 1 'no file other/d-test.sh' other/d-test.sh
echo changed >acceptance/a_test.go; echo d >acceptance/d_test.go
check changed-test 1 'up to the supervisor'
echo a >acceptance/a_test.go; rm other/c-test.sh
check removed-test 1 'up to the supervisor'
[ "$fails" = 0 ] || { echo "$fails failed"; exit 1; }
