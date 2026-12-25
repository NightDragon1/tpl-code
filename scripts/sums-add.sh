#!/usr/bin/env bash
# SPDX-FileCopyrightText: __JAHR__ __OWNER__
# SPDX-License-Identifier: __SPDX__
#
# Adds new acceptance tests to acceptance/SHA256SUMS (make sums-add).
#   sums-add.sh [<file>...]   default: every file below acceptance/, without README.md
# It only adds lines. A listed file keeps its line: once it has changed or is gone,
# this script and make sums are red until the supervisor has confirmed the change.
# .claude/settings.json keeps Claude Code from writing the list in any other way.
set -euo pipefail
cd "$(dirname "$0")/.."
list=acceptance/SHA256SUMS
die() { echo "sums-add: $*" >&2; exit 1; }

touch "$list"
if [ -s "$list" ] && ! sha256sum --quiet --strict -c "$list"; then
  die "a listed test has changed or is gone; its checksum is up to the supervisor, nothing added"
fi
if [ $# -eq 0 ]; then
  mapfile -d '' -t files < <(find acceptance -type f ! -path "$list" ! -name README.md ! -name .gitkeep -print0 | sort -z)
  set -- "${files[@]}"
fi
n=0
for f in "$@"; do
  [ -f "$f" ] || die "no file $f"
  [[ $f != *[\\[:cntrl:]]* ]] || die "file name with a backslash or control character"
  if ! grep -qxF -- "$f" <(cut -c67- "$list"); then
    sha256sum -- "$f" >>"$list"
    echo "added: $f"
    n=$((n + 1))
  fi
done
echo "sums-add: $n added, $(wc -l <"$list") listed"
